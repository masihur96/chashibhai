import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/bangla_text_renderer.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/admin_user_model.dart';
import '../providers/admin_user_provider.dart';

class AdminUserDetailsScreen extends StatefulWidget {
  final AdminUserModel user;

  const AdminUserDetailsScreen({
    super.key,
    required this.user,
  });

  @override
  State<AdminUserDetailsScreen> createState() => _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends State<AdminUserDetailsScreen> {
  late AdminUserModel _currentUser;
  bool _isRefreshing = false;
  bool _isProcessingAction = false;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      final token = context.read<AuthProvider>().token;
      final provider = context.read<AdminUserProvider>();
      final refreshed = await provider.refreshUser(
        widget.user.id,
        token: token,
      );
      if (mounted && refreshed != null) {
        setState(() => _currentUser = refreshed);
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _copyToClipboard(String text, String label, bool isBangla) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isBangla
                    ? '$label ক্লিপবোর্ডে কপি করা হয়েছে'
                    : '$label copied to clipboard',
                style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _openImageViewer({
    required String title,
    required String imageUrl,
    String? subtitle,
  }) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (dialogCtx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(dialogCtx),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitle != null && subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              style: GoogleFonts.jetBrainsMono(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty)
                      IconButton(
                        tooltip: 'Copy',
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: Colors.white70,
                          size: 20,
                        ),
                        onPressed: () {
                          final isBn =
                              context.read<AppStateProvider>().appLocale ==
                              'bn';
                          final value = subtitle.contains(':')
                              ? subtitle.split(':').sublist(1).join(':').trim()
                              : subtitle;
                          _copyToClipboard(value, 'NID', isBn);
                        },
                      ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        final expected = loadingProgress.expectedTotalBytes;
                        final progress = expected != null
                            ? loadingProgress.cumulativeBytesLoaded / expected
                            : null;
                        return Center(
                          child: CircularProgressIndicator(
                            value: progress,
                            color: Colors.white,
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white54,
                            size: 56,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Failed to load image',
                            style: GoogleFonts.outfit(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 14, top: 6),
                child: Text(
                  'Pinch or scroll to zoom in / out',
                  style: GoogleFonts.outfit(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showVerifyDialog(AdminUserModel user, bool isBangla) async {
    final targetState = !user.isVerified;
    final defaultReason = targetState
        ? (isBangla
              ? 'জাতীয় পরিচয়পত্র যাচাই ও নিশ্চিত করা হয়েছে।'
              : 'Valid NID provided and matched.')
        : (isBangla
              ? 'প্রশাসনিক পর্যালোচনা দ্বারা যাচাইকরণ প্রত্যাহার করা হয়েছে।'
              : 'Verification revoked upon administrative review.');

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _AuditReasonDialog(
        title: targetState
            ? (isBangla
                  ? 'কেওয়াইসি যাচাই ও অনুমোদন'
                  : 'Verify User Identity (KYC)')
            : (isBangla ? 'যাচাইকরণ প্রত্যাহার' : 'Revoke Verification'),
        message: targetState
            ? (isBangla
                  ? 'আপনি কি "${user.name}" এর জন্য কেওয়াইসি স্ট্যাটাস অনুমোদন করতে চান?'
                  : 'Confirm KYC verification for "${user.name}" (${user.role.toUpperCase()})?')
            : (isBangla
                  ? 'আপনি কি "${user.name}" এর ভেরিফাইড স্ট্যাটাস প্রত্যাহার করতে চান?'
                  : 'Revoke verified status for "${user.name}"?'),
        fieldLabel: isBangla
            ? 'যাচাইকরণের কারণ / অডিট নোট:'
            : 'Verification Reason / Audit Note:',
        fieldHint: isBangla ? 'কারণ লিখুন...' : 'Enter reason...',
        initialReason: defaultReason,
        confirmLabel: targetState
            ? (isBangla ? 'অনুমোদন নিশ্চিত করুন' : 'Confirm Verify')
            : (isBangla ? 'প্রত্যাহার করুন' : 'Revoke Status'),
        cancelLabel: isBangla ? 'বাতিল' : 'Cancel',
        icon: targetState
            ? Icons.verified_user_rounded
            : Icons.pending_actions_rounded,
        accentColor: targetState
            ? const Color(0xFF2E7D32)
            : Colors.amber.shade800,
        iconBgColor: targetState
            ? const Color(0xFFE8F5E9)
            : Colors.amber.shade50,
        warningText: (targetState && !user.hasCompleteKycData)
            ? (isBangla
                  ? 'সতর্কতা: এই ব্যবহারকারীর সম্পূর্ণ এনআইডি তথ্য (নম্বর ও সামনের/পেছনের ছবি) জমা নেই। তবুও অনুমোদন করার আগে যাচাই করুন।'
                  : 'Caution: This user has not submitted complete KYC data (NID number and both front/back photos). Double-check before approving.')
            : null,
        warningBgColor: Colors.amber.shade50,
        warningBorderColor: Colors.amber.shade300,
        warningTextColor: Colors.amber.shade900,
      ),
    );

    if (reason == null || !mounted) return;

    setState(() => _isProcessingAction = true);
    try {
      final token = context.read<AuthProvider>().token;
      final userProvider = context.read<AdminUserProvider>();
      final success = await userProvider.verifyUser(
        userId: user.id,
        isVerified: targetState,
        reason: reason,
        token: token,
      );
      if (!mounted) return;
      if (success) {
        setState(() {
          _currentUser =
              userProvider.getUserByIdLocal(user.id) ??
              _currentUser.copyWith(isVerified: targetState);
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                success ? Icons.check_circle_rounded : Icons.error_outline,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  success
                      ? (targetState
                            ? (isBangla
                                  ? '${user.name} এর কেওয়াইসি অনুমোদিত হয়েছে ($reason)'
                                  : '${user.name} verified: "$reason"')
                            : (isBangla
                                  ? '${user.name} এর যাচাইকরণ প্রত্যাহার করা হয়েছে'
                                  : '${user.name} unverified: "$reason"'))
                      : (userProvider.errorMessage ??
                            'Failed to update verification'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: success
              ? const Color(0xFF2E7D32)
              : Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessingAction = false);
      }
    }
  }

  Future<void> _showBanDialog(AdminUserModel user, bool isBangla) async {
    final targetState = !user.isBanned;
    final defaultReason = targetState
        ? (isBangla
              ? 'সন্দেহজনক কার্যকলাপ ও শর্তাবলী লঙ্ঘন।'
              : 'Suspicious activities / terms violation.')
        : (isBangla
              ? 'প্রশাসক কর্তৃক অ্যাকাউন্ট পুনঃসক্রিয় করা হয়েছে।'
              : 'Account reinstated by administrator.');

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _AuditReasonDialog(
        title: targetState
            ? (isBangla
                  ? 'অ্যাকাউন্ট স্থগিত / ব্যান'
                  : 'Suspend / Ban User Account')
            : (isBangla ? 'স্থগিতাদেশ প্রত্যাহার' : 'Reactivate User Account'),
        message: targetState
            ? (isBangla
                  ? 'আপনি কি নিশ্চিত যে "${user.name}" এর অ্যাকাউন্ট স্থগিত করতে চান?'
                  : 'Are you sure you want to suspend access for "${user.name}"?')
            : (isBangla
                  ? 'আপনি কি "${user.name}" এর অ্যাকাউন্ট পুনরায় সক্রিয় করতে চান?'
                  : 'Reactivate platform access for "${user.name}"?'),
        fieldLabel: isBangla
            ? 'স্থগিতের কারণ / অডিট নোট:'
            : 'Suspension Reason / Audit Note:',
        fieldHint: isBangla ? 'কারণ লিখুন...' : 'Enter reason...',
        initialReason: defaultReason,
        confirmLabel: targetState
            ? (isBangla ? 'স্থগিত নিশ্চিত করুন' : 'Confirm Suspension')
            : (isBangla ? 'সক্রিয় করুন' : 'Confirm Reactivation'),
        cancelLabel: isBangla ? 'বাতিল' : 'Cancel',
        icon: targetState ? Icons.block_rounded : Icons.lock_open_rounded,
        accentColor: targetState
            ? Colors.red.shade700
            : const Color(0xFF2E7D32),
        iconBgColor: targetState
            ? Colors.red.shade50
            : const Color(0xFFE8F5E9),
        warningText: targetState
            ? (isBangla
                  ? 'স্থগিত করা হলে ব্যবহারকারী অ্যাপে লগইন, নিলাম বা পণ্য ক্রয় করতে পারবেন না।'
                  : 'Banning this user will immediately block access to bidding, selling, and orders.')
            : null,
        warningBgColor: Colors.red.shade50,
        warningBorderColor: Colors.red.shade200,
        warningTextColor: Colors.red.shade800,
      ),
    );

    if (reason == null || !mounted) return;

    setState(() => _isProcessingAction = true);
    try {
      final token = context.read<AuthProvider>().token;
      final userProvider = context.read<AdminUserProvider>();
      final success = await userProvider.banUser(
        userId: user.id,
        isBanned: targetState,
        reason: reason,
        token: token,
      );
      if (!mounted) return;
      if (success) {
        setState(() {
          _currentUser =
              userProvider.getUserByIdLocal(user.id) ??
              _currentUser.copyWith(isBanned: targetState);
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                !success
                    ? Icons.error_outline
                    : targetState
                    ? Icons.block_rounded
                    : Icons.check_circle_rounded,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  success
                      ? (targetState
                            ? (isBangla
                                  ? '${user.name} এর অ্যাকাউন্ট স্থগিত করা হয়েছে ($reason)'
                                  : '${user.name} suspended: "$reason"')
                            : (isBangla
                                  ? '${user.name} এর স্থগিতাদেশ প্রত্যাহার করা হয়েছে ($reason)'
                                  : '${user.name} unsuspended: "$reason"'))
                      : (userProvider.errorMessage ??
                            'Failed to update user status'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          backgroundColor: !success
              ? Colors.red.shade700
              : targetState
              ? Colors.red.shade700
              : const Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessingAction = false);
      }
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'N/A';
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final user =
        context.watch<AdminUserProvider>().getUserByIdLocal(widget.user.id) ??
        _currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: Colors.grey.shade200, height: 1),
        ),
        title: Text(
          isBangla ? 'ব্যবহারকারীর বিস্তারিত ও কেওয়াইসি' : 'User Details & KYC',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: const Color(0xFF0F172A),
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
        actions: [
          IconButton(
            tooltip: isBangla ? 'রিফ্রেশ করুন' : 'Refresh',
            onPressed: _isRefreshing ? null : _handleRefresh,
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF2E7D32),
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: isBangla ? 'ইউজার আইডি কপি করুন' : 'Copy User ID',
            onPressed: () => _copyToClipboard(user.id, 'User ID', isBangla),
            icon: const Icon(Icons.copy_rounded, size: 20),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFF2E7D32),
        onRefresh: _handleRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroCard(user, isBangla),
                  const SizedBox(height: 16),
                  _buildKycCard(user, isBangla),
                  const SizedBox(height: 16),
                  _buildAccountInfoCard(user, isBangla),
                  const SizedBox(height: 16),
                  _buildLocationCard(user, isBangla),
                  const SizedBox(height: 16),
                  _buildTechnicalCard(user, isBangla),
                  const SizedBox(height: 16),
                  _buildModerationCard(user, isBangla),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Reusable Card Wrapper ──────────────────────────────────────────────────

  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: Colors.grey.shade200),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  // ─── Hero Profile Card ──────────────────────────────────────────────────────

  Widget _buildHeroCard(AdminUserModel user, bool isBangla) {
    final kycSummary = _kycSummaryText(user, isBangla);
    final kycSummaryColor = _kycSummaryColor(user);

    return Container(
      padding: const EdgeInsets.all(22),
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
          LayoutBuilder(
            builder: (context, constraints) {
              final avatar = _buildLargeAvatar(user, isBangla);
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: GoogleFonts.outfit(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildRoleBadge(user.role, isBangla),
                      _buildStatusBadge(
                        label: user.isVerified
                            ? (isBangla ? 'ভেরিফাইড' : 'VERIFIED')
                            : (isBangla ? 'অপেক্ষমাণ' : 'PENDING KYC'),
                        icon: user.isVerified
                            ? Icons.check_circle_rounded
                            : Icons.pending_rounded,
                        bg: user.isVerified
                            ? const Color(0xFFE8F5E9)
                            : const Color(0xFFFEF3C7),
                        fg: user.isVerified
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFFD97706),
                      ),
                      _buildStatusBadge(
                        label: user.nidVerified
                            ? (isBangla ? 'এনআইডি ভেরিফাইড' : 'NID VERIFIED')
                            : (isBangla
                                  ? 'এনআইডি অযাচাইকৃত'
                                  : 'NID UNVERIFIED'),
                        icon: user.nidVerified
                            ? Icons.badge_rounded
                            : Icons.badge_outlined,
                        bg: user.nidVerified
                            ? const Color(0xFFE0F2FE)
                            : const Color(0xFFF1F5F9),
                        fg: user.nidVerified
                            ? const Color(0xFF0284C7)
                            : const Color(0xFF64748B),
                      ),
                      if (user.isBanned)
                        _buildStatusBadge(
                          label: isBangla ? 'স্থগিত' : 'BANNED',
                          icon: Icons.block_rounded,
                          bg: const Color(0xFFFFE4E6),
                          fg: const Color(0xFFE11D48),
                        ),
                      if (user.isDeleted)
                        _buildStatusBadge(
                          label: isBangla ? 'মুছে ফেলা হয়েছে' : 'DELETED',
                          icon: Icons.delete_outline_rounded,
                          bg: Colors.grey.shade200,
                          fg: Colors.grey.shade800,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      _buildInlineCopyChip(
                        icon: Icons.phone_android_rounded,
                        text: user.phone.isNotEmpty ? user.phone : 'N/A',
                        isMono: false,
                        onCopy: user.phone.isNotEmpty
                            ? () => _copyToClipboard(
                                user.phone,
                                'Phone',
                                isBangla,
                              )
                            : null,
                      ),
                      _buildInlineCopyChip(
                        icon: Icons.tag_rounded,
                        text: user.id.length > 18
                            ? '${user.id.substring(0, 8)}...${user.id.substring(user.id.length - 6)}'
                            : user.id,
                        isMono: true,
                        onCopy: () =>
                            _copyToClipboard(user.id, 'User ID', isBangla),
                      ),
                    ],
                  ),
                ],
              );

              if (constraints.maxWidth >= 520) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    avatar,
                    const SizedBox(width: 20),
                    Expanded(child: info),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  avatar,
                  const SizedBox(height: 14),
                  info,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: Colors.grey.shade200),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final walletMetric = _buildMetricTile(
                icon: Icons.account_balance_wallet_rounded,
                iconColor: const Color(0xFF2E7D32),
                iconBg: const Color(0xFFE8F5E9),
                label: isBangla ? 'ওয়ালেট ব্যালেন্স' : 'Wallet Balance',
                value: isBangla
                    ? BanglaTextRenderer.formatTaka(user.walletBalance)
                    : '৳${user.walletBalance.toStringAsFixed(2)}',
              );
              final ratingMetric = _buildMetricTile(
                icon: Icons.star_rounded,
                iconColor: const Color(0xFFD97706),
                iconBg: const Color(0xFFFEF3C7),
                label: isBangla ? 'ব্যবহারকারী রেটিং' : 'User Rating',
                value:
                    '${user.rating.toStringAsFixed(1)} ★ (${user.ratingCount})',
              );
              final kycMetric = _buildMetricTile(
                icon: Icons.verified_user_rounded,
                iconColor: kycSummaryColor,
                iconBg: kycSummaryColor.withValues(alpha: 0.12),
                label: isBangla ? 'কেওয়াইসি অবস্থা' : 'KYC Status',
                value: kycSummary,
                valueColor: kycSummaryColor,
              );

              if (constraints.maxWidth >= 600) {
                return Row(
                  children: [
                    Expanded(child: walletMetric),
                    const SizedBox(width: 12),
                    Expanded(child: ratingMetric),
                    const SizedBox(width: 12),
                    Expanded(child: kycMetric),
                  ],
                );
              }
              return Column(
                children: [
                  walletMetric,
                  const SizedBox(height: 10),
                  ratingMetric,
                  const SizedBox(height: 10),
                  kycMetric,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLargeAvatar(AdminUserModel user, bool isBangla) {
    Color bg = const Color(0xFFDCFCE7);
    Color fg = const Color(0xFF16A34A);

    if (user.role == 'buyer') {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0284C7);
    } else if (user.role == 'admin') {
      bg = const Color(0xFFF3E8FF);
      fg = const Color(0xFF9333EA);
    }

    final initial = user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U';
    final hasAvatar = user.avatarUrl != null && user.avatarUrl!.isNotEmpty;

    return GestureDetector(
      onTap: hasAvatar
          ? () => _openImageViewer(
              title: isBangla ? '${user.name} এর ছবি' : "${user.name}'s Avatar",
              imageUrl: user.avatarUrl!,
            )
          : null,
      child: Stack(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bg,
              border: Border.all(
                color: fg.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: hasAvatar
                  ? Image.network(
                      user.avatarUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Center(
                        child: Text(
                          initial,
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.bold,
                            fontSize: 32,
                            color: fg,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        initial,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          fontSize: 32,
                          color: fg,
                        ),
                      ),
                    ),
            ),
          ),
          Positioned(
            bottom: 2,
            right: 2,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: user.isBanned ? Colors.red : const Color(0xFF16A34A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 11.5,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: valueColor ?? const Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── KYC Verification & Documents Card ──────────────────────────────────────

  Widget _buildKycCard(AdminUserModel user, bool isBangla) {
    final summaryText = _kycSummaryText(user, isBangla);
    final summaryColor = _kycSummaryColor(user);

    return _buildSectionCard(
      icon: Icons.verified_user_rounded,
      iconColor: summaryColor,
      iconBg: summaryColor.withValues(alpha: 0.12),
      title: isBangla
          ? 'কেওয়াইসি যাচাইকরণ ও নথিপত্র'
          : 'KYC Verification & Documents',
      trailing: _buildStatusBadge(
        label: summaryText.toUpperCase(),
        icon: user.isVerified
            ? Icons.verified_rounded
            : (user.hasAnyKycData
                  ? Icons.fact_check_outlined
                  : Icons.hourglass_empty_rounded),
        bg: summaryColor.withValues(alpha: 0.12),
        fg: summaryColor,
      ),
      children: [
        // Verification status pills
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _buildChecklistPill(
              label: isBangla ? 'অ্যাকাউন্ট ভেরিফাইড' : 'Account Verified',
              value: user.isVerified
                  ? (isBangla ? 'হ্যাঁ' : 'Yes')
                  : (isBangla ? 'না' : 'No'),
              isPositive: user.isVerified,
            ),
            _buildChecklistPill(
              label: isBangla ? 'এনআইডি ভেরিফাইড' : 'NID Verified',
              value: user.nidVerified
                  ? (isBangla ? 'হ্যাঁ' : 'Yes')
                  : (isBangla ? 'না' : 'No'),
              isPositive: user.nidVerified,
            ),
            _buildChecklistPill(
              label: isBangla ? 'নথিপত্র' : 'Documents',
              value: user.hasCompleteKycData
                  ? (isBangla ? 'সম্পূর্ণ (৩/৩)' : 'Complete (3/3)')
                  : user.hasAnyKycData
                  ? (isBangla
                        ? 'আংশিক (${_kycItemsCount(user)}/৩)'
                        : 'Partial (${_kycItemsCount(user)}/3)')
                  : (isBangla ? 'জমা দেওয়া হয়নি' : 'Not Submitted'),
              isPositive: user.hasCompleteKycData,
              isWarning: !user.hasCompleteKycData && user.hasAnyKycData,
            ),
          ],
        ),
        const SizedBox(height: 16),

        // NID Number Box
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.credit_card_rounded,
                size: 20,
                color: user.hasNidNumber
                    ? const Color(0xFF2E7D32)
                    : Colors.grey.shade400,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBangla ? 'জাতীয় পরিচয়পত্র নম্বর' : 'National ID (NID) Number',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.hasNidNumber
                          ? user.nidNumber!
                          : (isBangla ? 'জমা দেওয়া হয়নি' : 'Not submitted'),
                      style: user.hasNidNumber
                          ? GoogleFonts.jetBrainsMono(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                              letterSpacing: 0.6,
                            )
                          : GoogleFonts.outfit(
                              fontSize: 14,
                              color: Colors.grey.shade500,
                              fontStyle: FontStyle.italic,
                            ),
                    ),
                  ],
                ),
              ),
              if (user.hasNidNumber)
                IconButton(
                  tooltip: isBangla ? 'কপি করুন' : 'Copy NID',
                  onPressed: () =>
                      _copyToClipboard(user.nidNumber!, 'NID Number', isBangla),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: Colors.grey.shade700,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // NID Front & Back Cards
        LayoutBuilder(
          builder: (context, constraints) {
            final frontCard = _buildNidImageCard(
              title: isBangla ? 'এনআইডি সামনের দিক' : 'NID Front Side',
              imageUrl: user.nidFrontUrl,
              nidNumber: user.nidNumber,
              isBangla: isBangla,
            );
            final backCard = _buildNidImageCard(
              title: isBangla ? 'এনআইডি পেছনের দিক' : 'NID Back Side',
              imageUrl: user.nidBackUrl,
              nidNumber: user.nidNumber,
              isBangla: isBangla,
            );

            if (constraints.maxWidth >= 600) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: frontCard),
                  const SizedBox(width: 14),
                  Expanded(child: backCard),
                ],
              );
            }
            return Column(
              children: [
                frontCard,
                const SizedBox(height: 14),
                backCard,
              ],
            );
          },
        ),
        const SizedBox(height: 18),

        // Action Bar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: user.isVerified
                ? const Color(0xFFFFFBEB)
                : const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: user.isVerified
                  ? Colors.amber.shade200
                  : const Color(0xFFBBF7D0),
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    user.isVerified
                        ? Icons.verified_rounded
                        : Icons.policy_outlined,
                    size: 20,
                    color: user.isVerified
                        ? Colors.amber.shade800
                        : const Color(0xFF2E7D32),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      user.isVerified
                          ? (isBangla
                                ? 'এই ব্যবহারকারীর পরিচয় অনুমোদিত হয়েছে।'
                                : 'This user identity is currently verified.')
                          : (user.hasCompleteKycData
                                ? (isBangla
                                      ? 'এনআইডি নম্বর ও উভয় দিকের ছবি মিলিয়ে অনুমোদন করুন।'
                                      : 'Compare the NID number with both photos, then approve KYC.')
                                : (isBangla
                                      ? 'কেওয়াইসি নথিপত্র এখনো সম্পূর্ণ জমা হয়নি।'
                                      : 'KYC submission is incomplete or not yet uploaded.')),
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: user.isVerified
                            ? Colors.amber.shade900
                            : const Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _isProcessingAction
                    ? null
                    : () => _showVerifyDialog(user, isBangla),
                icon: _isProcessingAction
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        user.isVerified
                            ? Icons.pending_actions_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 18,
                      ),
                label: Text(
                  user.isVerified
                      ? (isBangla
                            ? 'যাচাইকরণ প্রত্যাহার'
                            : 'Revoke Verification')
                      : (isBangla
                            ? 'কেওয়াইসি অনুমোদন করুন'
                            : 'Approve KYC / Verify'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: user.isVerified
                      ? Colors.amber.shade800
                      : const Color(0xFF2E7D32),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChecklistPill({
    required String label,
    required String value,
    required bool isPositive,
    bool isWarning = false,
  }) {
    final color = isPositive
        ? const Color(0xFF2E7D32)
        : (isWarning ? const Color(0xFF0284C7) : Colors.grey.shade600);
    final bg = isPositive
        ? const Color(0xFFE8F5E9)
        : (isWarning ? const Color(0xFFE0F2FE) : const Color(0xFFF1F5F9));
    final icon = isPositive
        ? Icons.check_circle_rounded
        : (isWarning ? Icons.info_outline_rounded : Icons.cancel_outlined);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNidImageCard({
    required String title,
    required String? imageUrl,
    required String? nidNumber,
    required bool isBangla,
  }) {
    final hasImage = imageUrl != null && imageUrl.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  Icons.badge_outlined,
                  size: 16,
                  color: hasImage
                      ? const Color(0xFF2E7D32)
                      : Colors.grey.shade500,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
                if (hasImage)
                  Icon(
                    Icons.zoom_in_rounded,
                    size: 17,
                    color: Colors.grey.shade600,
                  ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: 16 / 10,
            child: hasImage
                ? Material(
                    color: Colors.grey.shade100,
                    child: InkWell(
                      onTap: () => _openImageViewer(
                        title: title,
                        imageUrl: imageUrl,
                        subtitle: (nidNumber != null && nidNumber.isNotEmpty)
                            ? 'NID: $nidNumber'
                            : null,
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              final expected =
                                  loadingProgress.expectedTotalBytes;
                              final progress = expected != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                        expected
                                  : null;
                              return Center(
                                child: CircularProgressIndicator(
                                  value: progress,
                                  color: const Color(0xFF2E7D32),
                                  strokeWidth: 2.5,
                                ),
                              );
                            },
                            errorBuilder: (_, __, ___) => Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.broken_image_outlined,
                                    size: 36,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isBangla
                                        ? 'ছবি লোড করা যায়নি'
                                        : 'Failed to load image',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.zoom_out_map_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isBangla ? 'জুম করুন' : 'Tap to zoom',
                                    style: GoogleFonts.outfit(
                                      fontSize: 11,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Container(
                    color: const Color(0xFFF1F5F9),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.image_not_supported_outlined,
                          size: 34,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isBangla ? 'আপলোড করা হয়নি' : 'Not uploaded',
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ─── Contact & Account Info Card ────────────────────────────────────────────

  Widget _buildAccountInfoCard(AdminUserModel user, bool isBangla) {
    return _buildSectionCard(
      icon: Icons.person_outline_rounded,
      iconColor: const Color(0xFF0284C7),
      iconBg: const Color(0xFFE0F2FE),
      title: isBangla ? 'যোগাযোগ ও অ্যাকাউন্ট তথ্য' : 'Contact & Account Info',
      children: [
        _buildInfoRow(
          icon: Icons.tag_rounded,
          label: isBangla ? 'ইউজার আইডি' : 'User ID',
          value: user.id,
          isMono: true,
          onCopy: () => _copyToClipboard(user.id, 'User ID', isBangla),
        ),
        _buildInfoRow(
          icon: Icons.phone_android_rounded,
          label: isBangla ? 'ফোন নম্বর' : 'Phone',
          value: user.phone.isNotEmpty ? user.phone : 'N/A',
          onCopy: user.phone.isNotEmpty
              ? () => _copyToClipboard(user.phone, 'Phone', isBangla)
              : null,
        ),
        _buildInfoRow(
          icon: Icons.email_outlined,
          label: isBangla ? 'ইমেইল' : 'Email',
          value: user.email ?? (isBangla ? 'দেওয়া হয়নি' : 'Not provided'),
          isMuted: user.email == null,
          onCopy: user.email != null
              ? () => _copyToClipboard(user.email!, 'Email', isBangla)
              : null,
        ),
        _buildInfoRow(
          icon: Icons.manage_accounts_outlined,
          label: isBangla ? 'ভূমিকা' : 'Role',
          value: user.role.toUpperCase(),
        ),
        _buildInfoRow(
          icon: Icons.calendar_today_rounded,
          label: isBangla ? 'যোগদানের তারিখ' : 'Member Since',
          value: _formatDate(user.createdAt),
        ),
        _buildInfoRow(
          icon: Icons.update_rounded,
          label: isBangla ? 'সর্বশেষ আপডেট' : 'Last Updated',
          value: _formatDate(user.updatedAt),
        ),
        _buildInfoRow(
          icon: user.isDeleted
              ? Icons.delete_outline_rounded
              : Icons.check_circle_outline_rounded,
          label: isBangla ? 'অ্যাকাউন্ট অবস্থা' : 'Deletion Status',
          value: user.isDeleted
              ? '${isBangla ? 'মুছে ফেলা হয়েছে' : 'Deleted'} (${_formatDate(user.deletedAt)})'
              : (isBangla ? 'সক্রিয়' : 'Active'),
          valueColor: user.isDeleted
              ? Colors.red.shade700
              : const Color(0xFF2E7D32),
        ),
      ],
    );
  }

  // ─── Location & Address Card ────────────────────────────────────────────────

  Widget _buildLocationCard(AdminUserModel user, bool isBangla) {
    final coordText = user.hasCoordinates
        ? '${user.latitude!.toStringAsFixed(6)}, ${user.longitude!.toStringAsFixed(6)}'
        : (isBangla ? 'পাওয়া যায়নি' : 'Not available');

    return _buildSectionCard(
      icon: Icons.location_on_outlined,
      iconColor: const Color(0xFFE11D48),
      iconBg: const Color(0xFFFFE4E6),
      title: isBangla ? 'অবস্থান ও ঠিকানা' : 'Location & Address',
      children: [
        _buildInfoRow(
          icon: Icons.map_outlined,
          label: isBangla ? 'জেলা' : 'District',
          value: user.district ?? (isBangla ? 'দেওয়া হয়নি' : 'Not provided'),
          isMuted: user.district == null,
        ),
        _buildInfoRow(
          icon: Icons.home_outlined,
          label: isBangla ? 'সম্পূর্ণ ঠিকানা' : 'Address',
          value: user.address ?? (isBangla ? 'দেওয়া হয়নি' : 'Not provided'),
          isMuted: user.address == null,
          onCopy: user.address != null
              ? () => _copyToClipboard(user.address!, 'Address', isBangla)
              : null,
        ),
        _buildInfoRow(
          icon: Icons.my_location_rounded,
          label: isBangla ? 'জিপিএস স্থানাঙ্ক' : 'GPS Coordinates',
          value: coordText,
          isMono: user.hasCoordinates,
          isMuted: !user.hasCoordinates,
          onCopy: user.hasCoordinates
              ? () => _copyToClipboard(coordText, 'Coordinates', isBangla)
              : null,
        ),
        if (user.hasCoordinates) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade200),
                borderRadius: BorderRadius.circular(14),
              ),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(user.latitude!, user.longitude!),
                  initialZoom: 15,
                  minZoom: 4,
                  maxZoom: 18,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.chashibhai',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(user.latitude!, user.longitude!),
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFFE11D48),
                          size: 44,
                        ),
                      ),
                    ],
                  ),
                  SimpleAttributionLayer(
                    builder: (_) => const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ─── Technical & Notification Metadata Card ─────────────────────────────────

  Widget _buildTechnicalCard(AdminUserModel user, bool isBangla) {
    final tokenPreview = user.hasFcmToken
        ? (user.fcmToken!.length > 44
              ? '${user.fcmToken!.substring(0, 24)}...${user.fcmToken!.substring(user.fcmToken!.length - 14)}'
              : user.fcmToken!)
        : (isBangla ? 'নিবন্ধিত নয়' : 'Not registered');

    return _buildSectionCard(
      icon: Icons.notifications_active_outlined,
      iconColor: const Color(0xFF9333EA),
      iconBg: const Color(0xFFF3E8FF),
      title: isBangla
          ? 'প্রযুক্তিগত ও নোটিফিকেশন তথ্য'
          : 'Technical & Notification Metadata',
      children: [
        _buildInfoRow(
          icon: Icons.phonelink_ring_outlined,
          label: isBangla ? 'পুশ নোটিফিকেশন (FCM)' : 'FCM Push Status',
          value: user.hasFcmToken
              ? (isBangla ? 'নিবন্ধিত' : 'Registered')
              : (isBangla ? 'নিবন্ধিত নয়' : 'Not Registered'),
          valueColor: user.hasFcmToken
              ? const Color(0xFF2E7D32)
              : Colors.grey.shade600,
        ),
        _buildInfoRow(
          icon: Icons.key_outlined,
          label: isBangla ? 'এফসিএম টোকেন' : 'FCM Token',
          value: tokenPreview,
          isMono: user.hasFcmToken,
          isMuted: !user.hasFcmToken,
          onCopy: user.hasFcmToken
              ? () => _copyToClipboard(user.fcmToken!, 'FCM Token', isBangla)
              : null,
        ),
      ],
    );
  }

  // ─── Account Moderation Card ────────────────────────────────────────────────

  Widget _buildModerationCard(AdminUserModel user, bool isBangla) {
    return _buildSectionCard(
      icon: Icons.admin_panel_settings_outlined,
      iconColor: user.isBanned ? Colors.red.shade700 : Colors.grey.shade700,
      iconBg: user.isBanned ? Colors.red.shade50 : Colors.grey.shade100,
      title: isBangla ? 'অ্যাকাউন্ট নিয়ন্ত্রণ' : 'Account Moderation',
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Text(
                user.isBanned
                    ? (isBangla
                          ? 'এই অ্যাকাউন্টটি বর্তমানে স্থগিত রয়েছে। পুনরায় সক্রিয় করলে ব্যবহারকারী আবার বিড, বিক্রয় ও অর্ডার করতে পারবেন।'
                          : 'This account is currently suspended. Reinstating access restores bidding, selling, and order placement.')
                    : (isBangla
                          ? 'শর্তাবলী লঙ্ঘন বা সন্দেহজনক কার্যকলাপের কারণে এই অ্যাকাউন্টটি স্থগিত করা যাবে।'
                          : 'Suspend this account if suspicious activity or policy violations are detected.'),
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  color: Colors.grey.shade700,
                  height: 1.4,
                ),
              ),
            ),
            user.isBanned
                ? ElevatedButton.icon(
                    onPressed: _isProcessingAction
                        ? null
                        : () => _showBanDialog(user, isBangla),
                    icon: const Icon(Icons.lock_open_rounded, size: 18),
                    label: Text(
                      isBangla ? 'স্থগিতাদেশ প্রত্যাহার' : 'Unban Account',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: _isProcessingAction
                        ? null
                        : () => _showBanDialog(user, isBangla),
                    icon: const Icon(Icons.block_rounded, size: 18),
                    label: Text(
                      isBangla
                          ? 'অ্যাকাউন্ট স্থগিত করুন'
                          : 'Suspend / Ban Account',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
          ],
        ),
      ],
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  int _kycItemsCount(AdminUserModel user) {
    int count = 0;
    if (user.hasNidNumber) count++;
    if (user.hasNidFront) count++;
    if (user.hasNidBack) count++;
    return count;
  }

  String _kycSummaryText(AdminUserModel user, bool isBangla) {
    if (user.isVerified) {
      return isBangla ? 'যাচাইকৃত' : 'Verified';
    }
    if (user.hasCompleteKycData) {
      return isBangla ? 'নথি জমা' : 'Docs Submitted';
    }
    if (user.hasAnyKycData) {
      return isBangla ? 'অসম্পূর্ণ' : 'Incomplete';
    }
    return isBangla ? 'জমা হয়নি' : 'Not Submitted';
  }

  Color _kycSummaryColor(AdminUserModel user) {
    if (user.isVerified) return const Color(0xFF2E7D32);
    if (user.hasCompleteKycData) return const Color(0xFF0284C7);
    if (user.hasAnyKycData) return const Color(0xFFD97706);
    return const Color(0xFF64748B);
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    bool isMono = false,
    bool isMuted = false,
    Color? valueColor,
    VoidCallback? onCopy,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 17, color: Colors.grey.shade500),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: isMono
                  ? GoogleFonts.jetBrainsMono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: valueColor ??
                          (isMuted
                              ? Colors.grey.shade500
                              : const Color(0xFF0F172A)),
                    )
                  : GoogleFonts.outfit(
                      fontSize: 13.5,
                      fontWeight: isMuted ? FontWeight.w400 : FontWeight.w600,
                      fontStyle: isMuted ? FontStyle.italic : FontStyle.normal,
                      color: valueColor ??
                          (isMuted
                              ? Colors.grey.shade500
                              : const Color(0xFF0F172A)),
                    ),
            ),
          ),
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInlineCopyChip({
    required IconData icon,
    required String text,
    required bool isMono,
    VoidCallback? onCopy,
  }) {
    return InkWell(
      onTap: onCopy,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FA),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.grey.shade600),
            const SizedBox(width: 6),
            Text(
              text,
              style: isMono
                  ? GoogleFonts.jetBrainsMono(
                      fontSize: 11.5,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    )
                  : GoogleFonts.outfit(
                      fontSize: 12.5,
                      color: Colors.grey.shade800,
                      fontWeight: FontWeight.w500,
                    ),
            ),
            if (onCopy != null) ...[
              const SizedBox(width: 5),
              Icon(Icons.copy_rounded, size: 12, color: Colors.grey.shade500),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRoleBadge(String role, bool isBangla) {
    Color bg = const Color(0xFFDCFCE7);
    Color fg = const Color(0xFF16A34A);
    String label = isBangla ? 'কৃষক' : 'FARMER';

    if (role.toLowerCase() == 'buyer') {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0284C7);
      label = isBangla ? 'ক্রেতা' : 'BUYER';
    } else if (role.toLowerCase() == 'admin') {
      bg = const Color(0xFFF3E8FF);
      fg = const Color(0xFF9333EA);
      label = isBangla ? 'অ্যাডমিন' : 'ADMIN';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );
  }

  Widget _buildStatusBadge({
    required String label,
    required IconData icon,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Reusable Audit Reason Dialog ─────────────────────────────────────────────

class _AuditReasonDialog extends StatefulWidget {
  final String title;
  final String message;
  final String fieldLabel;
  final String fieldHint;
  final String initialReason;
  final String confirmLabel;
  final String cancelLabel;
  final IconData icon;
  final Color accentColor;
  final Color iconBgColor;
  final String? warningText;
  final Color? warningBgColor;
  final Color? warningBorderColor;
  final Color? warningTextColor;

  const _AuditReasonDialog({
    required this.title,
    required this.message,
    required this.fieldLabel,
    required this.fieldHint,
    required this.initialReason,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.icon,
    required this.accentColor,
    required this.iconBgColor,
    this.warningText,
    this.warningBgColor,
    this.warningBorderColor,
    this.warningTextColor,
  });

  @override
  State<_AuditReasonDialog> createState() => _AuditReasonDialogState();
}

class _AuditReasonDialogState extends State<_AuditReasonDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialReason);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: widget.iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(widget.icon, color: widget.accentColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              widget.title,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.warningText != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: widget.warningBgColor ?? Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.warningBorderColor ?? Colors.amber.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: widget.warningTextColor ?? Colors.amber.shade900,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.warningText!,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color:
                              widget.warningTextColor ?? Colors.amber.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              widget.message,
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: Colors.grey.shade800,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.fieldLabel,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _controller,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: widget.fieldHint,
                filled: true,
                fillColor: const Color(0xFFF8F9FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: widget.accentColor,
                    width: 1.5,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            widget.cancelLabel,
            style: GoogleFonts.outfit(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.accentColor,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(
            widget.confirmLabel,
            style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
