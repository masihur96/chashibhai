import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class KycVerificationCard extends StatefulWidget {
  final AppUser user;
  final String languageCode;

  const KycVerificationCard({
    super.key,
    required this.user,
    required this.languageCode,
  });

  @override
  State<KycVerificationCard> createState() => _KycVerificationCardState();
}

class _KycVerificationCardState extends State<KycVerificationCard> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _nidNumberController;

  UploadFileItem? _nidFrontItem;
  UploadFileItem? _nidBackItem;
  bool _isSubmitting = false;

  bool get _isBn => widget.languageCode == 'bn';

  @override
  void initState() {
    super.initState();
    _nidNumberController = TextEditingController(
      text: widget.user.nidNumber ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant KycVerificationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.nidNumber != widget.user.nidNumber &&
        _nidNumberController.text.trim().isEmpty &&
        widget.user.nidNumber != null &&
        widget.user.nidNumber!.isNotEmpty) {
      _nidNumberController.text = widget.user.nidNumber!;
    }
  }

  @override
  void dispose() {
    _nidNumberController.dispose();
    super.dispose();
  }

  Future<void> _pickNidImage({
    required bool isFront,
    required ImageSource source,
  }) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;

      final item = await UploadFileItem.fromXFile(file);
      if (!mounted) return;

      setState(() {
        if (isFront) {
          _nidFrontItem = item;
        } else {
          _nidBackItem = item;
        }
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showSnackBar(
        message: _isBn
            ? 'ক্যামেরা বা গ্যালারি অ্যাক্সেস করা যায়নি: ${e.message ?? ''}'
            : 'Could not access camera/gallery: ${e.message ?? ''}',
        color: AppColors.error,
        icon: Icons.error_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        message: _isBn ? 'ছবি নির্বাচন ব্যর্থ হয়েছে' : 'Failed to pick image',
        color: AppColors.error,
        icon: Icons.error_outline_rounded,
      );
    }
  }

  void _showNidImageOptions({
    required bool isFront,
    String? existingUrl,
    UploadFileItem? localItem,
  }) {
    final hasImage = localItem != null ||
        (existingUrl != null && existingUrl.trim().isNotEmpty);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isFront
                    ? (_isBn ? 'এনআইডি সামনের দিক' : 'NID Front Side')
                    : (_isBn ? 'এনআইডি পেছনের দিক' : 'NID Back Side'),
                style: GoogleFonts.outfit(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              if (hasImage) ...[
                _sheetTile(
                  icon: Icons.visibility_outlined,
                  iconColor: const Color(0xFF0284C7),
                  iconBg: const Color(0xFFE0F2FE),
                  title: _isBn ? 'বড় করে দেখুন' : 'View Full Image',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openImagePreview(
                      title: isFront
                          ? (_isBn ? 'এনআইডি সামনের দিক' : 'NID Front Side')
                          : (_isBn ? 'এনআইডি পেছনের দিক' : 'NID Back Side'),
                      localItem: localItem,
                      networkUrl: existingUrl,
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
              _sheetTile(
                icon: Icons.camera_alt_rounded,
                iconColor: AppColors.primary,
                iconBg: const Color(0xFFE8F5E9),
                title: _isBn ? 'ক্যামেরা দিয়ে ছবি তুলুন' : 'Take Photo',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickNidImage(isFront: isFront, source: ImageSource.camera);
                },
              ),
              const SizedBox(height: 10),
              _sheetTile(
                icon: Icons.photo_library_rounded,
                iconColor: const Color(0xFFD97706),
                iconBg: const Color(0xFFFEF3C7),
                title: _isBn ? 'গ্যালারি থেকে বাছুন' : 'Choose from Gallery',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickNidImage(isFront: isFront, source: ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF8FAF9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9EEEC)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  void _openImagePreview({
    required String title,
    UploadFileItem? localItem,
    String? networkUrl,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              color: const Color(0xFF141414),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.65,
                ),
                child: localItem != null
                    ? Image.memory(localItem.bytes, fit: BoxFit.contain)
                    : Image.network(
                        networkUrl!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Padding(
                          padding: EdgeInsets.all(40),
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 48,
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitKyc() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (_nidFrontItem == null || _nidBackItem == null) {
      _showSnackBar(
        message: _isBn
            ? 'অনুগ্রহ করে এনআইডি-এর সামনের ও পেছনের উভয় দিকের ছবি আপলোড করুন'
            : 'Please select both NID Front and NID Back images',
        color: AppColors.warning,
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.submitKyc(
      nidNumber: _nidNumberController.text.trim(),
      nidFront: _nidFrontItem!,
      nidBack: _nidBackItem!,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      setState(() {
        _nidFrontItem = null;
        _nidBackItem = null;
      });
      _showSnackBar(
        message: _isBn
            ? 'কেওয়াইসি ডকুমেন্ট সফলভাবে জমা দেওয়া হয়েছে!'
            : 'KYC documents submitted successfully!',
        color: AppColors.primary,
        icon: Icons.check_circle_outline_rounded,
      );
    } else {
      _showSnackBar(
        message: authProvider.errorMessage ??
            (_isBn
                ? 'কেওয়াইসি জমা দেওয়া যায়নি। আবার চেষ্টা করুন।'
                : 'Failed to submit KYC. Please try again.'),
        color: AppColors.error,
        icon: Icons.error_outline_rounded,
        durationSeconds: 4,
      );
    }
  }

  void _showSnackBar({
    required String message,
    required Color color,
    required IconData icon,
    int durationSeconds = 2,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w500,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: Duration(seconds: durationSeconds),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isVerified = widget.user.isVerified;
    final rawStatus = (widget.user.kycStatus ?? '').trim().toLowerCase();
    final isPending = !isVerified &&
        (rawStatus == 'pending' ||
            rawStatus == 'submitted' ||
            rawStatus == 'under_review');

    final Color badgeBg;
    final Color badgeFg;
    final String badgeText;
    if (isVerified) {
      badgeBg = const Color(0xFFD1FAE5);
      badgeFg = const Color(0xFF047857);
      badgeText = _isBn ? 'ভেরিফাইড' : 'Verified';
    } else if (isPending) {
      badgeBg = const Color(0xFFFEF3C7);
      badgeFg = const Color(0xFFB45309);
      badgeText = _isBn ? 'পর্যালোচনাধীন' : 'Pending Review';
    } else {
      badgeBg = const Color(0xFFF3F4F6);
      badgeFg = const Color(0xFF4B5563);
      badgeText = _isBn ? 'ভেরিফাইড নয়' : 'Not Verified';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.primary,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isBn ? 'কেওয়াইসি যাচাইকরণ (NID)' : 'KYC Verification (NID)',
                        style: GoogleFonts.outfit(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        _isBn
                            ? 'জাতীয় পরিচয়পত্রের নম্বর ও উভয় দিকের ছবি দিন'
                            : 'Upload your National ID front & back images',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: Color(0xFFEEEEEE)),
            ),

            // NID Number Field
            TextFormField(
              controller: _nidNumberController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              validator: (v) {
                final val = (v ?? '').trim();
                if (val.isEmpty) {
                  return _isBn
                      ? 'এনআইডি নম্বর লিখুন'
                      : 'Please enter your NID number';
                }
                if (val.length < 10 || val.length > 17) {
                  return _isBn
                      ? 'সঠিক ১০-১৭ ডিজিটের এনআইডি নম্বর দিন'
                      : 'Enter a valid 10-17 digit NID number';
                }
                return null;
              },
              decoration: InputDecoration(
                labelText: _isBn ? 'এনআইডি নম্বর *' : 'NID Number *',
                hintText: 'e.g. 1234567890123',
                prefixIcon: const Icon(
                  Icons.credit_card_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
                filled: true,
                fillColor: const Color(0xFFF9FBFA),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                labelStyle: GoogleFonts.outfit(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // NID Front & Back Side Views
            Row(
              children: [
                Expanded(
                  child: _buildNidSideCard(
                    label: _isBn ? 'এনআইডি সামনের দিক' : 'NID Front Side',
                    localItem: _nidFrontItem,
                    networkUrl: widget.user.nidFrontUrl,
                    onTap: () => _showNidImageOptions(
                      isFront: true,
                      existingUrl: widget.user.nidFrontUrl,
                      localItem: _nidFrontItem,
                    ),
                    onPreview: () => _openImagePreview(
                      title: _isBn ? 'এনআইডি সামনের দিক' : 'NID Front Side',
                      localItem: _nidFrontItem,
                      networkUrl: widget.user.nidFrontUrl,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildNidSideCard(
                    label: _isBn ? 'এনআইডি পেছনের দিক' : 'NID Back Side',
                    localItem: _nidBackItem,
                    networkUrl: widget.user.nidBackUrl,
                    onTap: () => _showNidImageOptions(
                      isFront: false,
                      existingUrl: widget.user.nidBackUrl,
                      localItem: _nidBackItem,
                    ),
                    onPreview: () => _openImagePreview(
                      title: _isBn ? 'এনআইডি পেছনের দিক' : 'NID Back Side',
                      localItem: _nidBackItem,
                      networkUrl: widget.user.nidBackUrl,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Submit KYC Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitKyc,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.2,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_outlined, size: 19),
                label: Text(
                  _isSubmitting
                      ? (_isBn ? 'জমা দেওয়া হচ্ছে...' : 'Submitting KYC...')
                      : (_isBn ? 'কেওয়াইসি জমা দিন' : 'Submit KYC'),
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNidSideCard({
    required String label,
    required UploadFileItem? localItem,
    required String? networkUrl,
    required VoidCallback onTap,
    required VoidCallback onPreview,
  }) {
    final hasNetwork = networkUrl != null && networkUrl.trim().isNotEmpty;
    final hasImage = localItem != null || hasNetwork;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: const Color(0xFFF8FAF9),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: _isSubmitting ? null : onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 112,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasImage
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : const Color(0xFFD5DDD8),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: hasImage
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          localItem != null
                              ? Image.memory(localItem.bytes, fit: BoxFit.cover)
                              : Image.network(
                                  networkUrl!.trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _buildEmptyPlaceholder(),
                                ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: GestureDetector(
                              onTap: onPreview,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.zoom_in_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4,
                                horizontal: 6,
                              ),
                              color: Colors.black.withValues(alpha: 0.55),
                              child: Text(
                                _isBn ? 'পরিবর্তন করতে ট্যাপ করুন' : 'Tap to change',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : _buildEmptyPlaceholder(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyPlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.add_a_photo_outlined,
            color: AppColors.primary,
            size: 20,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isBn ? 'ছবি আপলোড করুন' : 'Tap to upload',
          style: GoogleFonts.outfit(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
