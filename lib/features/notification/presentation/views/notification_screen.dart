import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../services/notification_service.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../state/notification_provider.dart';
import '../utils/notification_navigation_helper.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static const Color _primaryGreen = Color(0xFF2E7D32);
  static const Color _darkGreen = Color(0xFF1B5E20);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadNotifications();
    });
  }

  String? _resolveAuthToken() {
    try {
      return context.read<AuthProvider>().token;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadNotifications() async {
    final provider = context.read<NotificationProvider>();
    final list = await provider.fetchNotifications(token: _resolveAuthToken());
    if (mounted) {
      try {
        context.read<AppStateProvider>().setNotifications(list);
      } catch (_) {}
    }
  }

  Future<void> _handleSendTestNotification(
    NotificationProvider provider,
    bool isBangla,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final success = await provider.sendTestNotification(
      authToken: _resolveAuthToken(),
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (isBangla
                  ? 'টেস্ট নোটিফিকেশন পাঠানো হয়েছে!'
                  : 'Test notification sent successfully!')
              : (isBangla
                  ? 'টেস্ট নোটিফিকেশন পাঠানো যায়নি'
                  : 'Could not send test notification'),
        ),
        backgroundColor: success ? _primaryGreen : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final notifications = provider.notifications;
    final allCount = provider.total;
    final unreadCount = provider.unreadCount;
    final isLoading = provider.isLoading;
    final isBangla = context.watch<AppStateProvider>().isBangla;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  isBangla ? 'বিজ্ঞপ্তি' : 'Notifications',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                if (unreadCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$unreadCount',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Text(
              unreadCount > 0
                  ? (isBangla
                      ? '$unreadCountটি অপঠিত বিজ্ঞপ্তি'
                      : '$unreadCount unread notification(s)')
                  : (isBangla ? 'সব হালনাগাদ' : 'All caught up'),
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          if (unreadCount > 0)
            TextButton.icon(
              onPressed: provider.isMarkingRead
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await provider.markAllAsRead(
                        token: _resolveAuthToken(),
                      );
                      if (!context.mounted) return;
                      try {
                        context
                            .read<AppStateProvider>()
                            .setNotifications(provider.allNotifications);
                      } catch (_) {}
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? (isBangla
                                    ? 'সব বিজ্ঞপ্তি পঠিত হিসেবে চিহ্নিত হয়েছে'
                                    : 'All notifications marked as read')
                                : (isBangla
                                    ? 'কিছু বিজ্ঞপ্তি পঠিত করা যায়নি'
                                    : 'Some notifications could not be marked as read'),
                          ),
                          backgroundColor:
                              ok ? _primaryGreen : Colors.orange.shade800,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
              icon: provider.isMarkingRead
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.done_all_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
              label: Text(
                isBangla ? 'সব পঠিত' : 'Mark all read',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          IconButton(
            tooltip: isBangla ? 'রিফ্রেশ' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadNotifications,
          ),
          PopupMenuButton<String>(
            tooltip: isBangla ? 'আরও অপশন' : 'More options',
            onSelected: (value) {
              if (value == 'send_test') {
                _handleSendTestNotification(provider, isBangla);
              } else if (value == 'preferences') {
                _showTopicPreferencesSheet(isBangla);
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'send_test',
                enabled: !provider.isSendingTest,
                child: Row(
                  children: [
                    const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: _primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isBangla
                          ? 'টেস্ট নোটিফিকেশন পাঠান'
                          : 'Send Test Notification',
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'preferences',
                child: Row(
                  children: [
                    const Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: _primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isBangla
                          ? 'টপিক ও পুশ সেটিংস'
                          : 'Notification Preferences',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
        backgroundColor: _primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),

          // ─── Read Status Tabs ─────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _buildStatusTab(
                  label: isBangla ? 'সকল ($allCount)' : 'All ($allCount)',
                  isSelected: provider.filterIsRead == null,
                  onTap: () => provider.setFilterIsRead(null),
                ),
                const SizedBox(width: 8),
                _buildStatusTab(
                  label: isBangla
                      ? 'অপঠিত ($unreadCount)'
                      : 'Unread ($unreadCount)',
                  isSelected: provider.filterIsRead == false,
                  onTap: () => provider.setFilterIsRead(false),
                ),
                const SizedBox(width: 8),
                _buildStatusTab(
                  label: isBangla ? 'পঠিত' : 'Read',
                  isSelected: provider.filterIsRead == true,
                  onTap: () => provider.setFilterIsRead(true),
                ),
              ],
            ),
          ),

          // ─── Type Filter Chips ────────────────────────────────────────────
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                _buildTypeChip('all', isBangla ? 'সব ধরণ' : 'All Types', provider),
                _buildTypeChip('order', isBangla ? 'অর্ডার' : 'Orders', provider),
                _buildTypeChip('bid', isBangla ? 'বিড ও নিলাম' : 'Bids & Auctions', provider),
                _buildTypeChip('negotiation', isBangla ? 'দরদাম' : 'Negotiations', provider),
                _buildTypeChip('demand', isBangla ? 'ডিমান্ড' : 'Demands', provider),
                _buildTypeChip('group', isBangla ? 'বাইয়িং গ্রুপ' : 'Group Buys', provider),
                _buildTypeChip('payment', isBangla ? 'পেমেন্ট' : 'Payments', provider),
                _buildTypeChip('alert', isBangla ? 'সতর্কতা' : 'Alerts', provider),
                _buildTypeChip('promo', isBangla ? 'প্রোমো' : 'Promos', provider),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // ─── Notifications List ───────────────────────────────────────────
          Expanded(
            child: RefreshIndicator(
              color: _primaryGreen,
              onRefresh: _loadNotifications,
              child: isLoading && allCount == 0
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(color: _primaryGreen),
                          const SizedBox(height: 12),
                          Text(
                            isBangla
                                ? 'বিজ্ঞপ্তি লোড হচ্ছে...'
                                : 'Loading notifications...',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    )
                  : provider.errorMessage != null && allCount == 0
                      ? _buildErrorState(provider, isBangla)
                      : notifications.isEmpty
                          ? _buildEmptyState(provider, isBangla)
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              itemCount: notifications.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final notification = notifications[index];
                                return _buildNotificationCard(
                                  notification,
                                  provider,
                                  isBangla,
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(NotificationProvider provider, bool isBangla) {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyStateWidget(
              icon: Icons.cloud_off_rounded,
              title: isBangla
                  ? 'বিজ্ঞপ্তি লোড করা যায়নি'
                  : 'Unable to Load Notifications',
              subtitle: provider.errorMessage ??
                  (isBangla
                      ? 'দয়া করে আবার চেষ্টা করুন।'
                      : 'Please check your connection and try again.'),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadNotifications,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(isBangla ? 'আবার চেষ্টা করুন' : 'Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryGreen,
                foregroundColor: Colors.white,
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

  Widget _buildEmptyState(NotificationProvider provider, bool isBangla) {
    final hasFilter =
        provider.filterIsRead != null || provider.filterType != 'all';
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyStateWidget(
              icon: Icons.notifications_none_rounded,
              title: isBangla
                  ? 'কোন বিজ্ঞপ্তি পাওয়া যায়নি'
                  : 'No Notifications Found',
              subtitle: hasFilter
                  ? (isBangla
                      ? 'বর্তমান ফিল্টারে কোন বিজ্ঞপ্তি নেই। সব বিজ্ঞপ্তি দেখতে ফিল্টার রিসেট করুন।'
                      : 'No notifications match your current filter. Reset filters to view all notifications.')
                  : (isBangla
                      ? 'অর্ডার, বিড, দরদাম, ডিমান্ড এবং বাজারের নতুন আপডেট এখানে দেখা যাবে।'
                      : 'Updates about orders, bids, negotiations, demands, and market alerts will appear here.'),
            ),
            const SizedBox(height: 16),
            if (hasFilter)
              OutlinedButton.icon(
                onPressed: provider.resetFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: Text(isBangla ? 'সব বিজ্ঞপ্তি দেখুন' : 'Show All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryGreen,
                  side: const BorderSide(color: _primaryGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              )
            else
              OutlinedButton.icon(
                onPressed: provider.isSendingTest
                    ? null
                    : () => _handleSendTestNotification(provider, isBangla),
                icon: const Icon(Icons.notifications_active_outlined, size: 16),
                label: Text(
                  isBangla
                      ? 'টেস্ট নোটিফিকেশন পাঠান'
                      : 'Send Test Notification',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryGreen,
                  side: const BorderSide(color: _primaryGreen),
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

  Widget _buildStatusTab({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? _primaryGreen : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? _primaryGreen : Colors.grey.shade300,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChip(
    String typeKey,
    String label,
    NotificationProvider provider,
  ) {
    final isSelected = provider.filterType == typeKey;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => provider.setFilterType(typeKey),
        selectedColor: _primaryGreen.withValues(alpha: 0.15),
        checkmarkColor: _primaryGreen,
        backgroundColor: Colors.white,
        side: BorderSide(
          color: isSelected ? _primaryGreen : Colors.grey.shade300,
        ),
        labelStyle: TextStyle(
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? _primaryGreen : Colors.grey.shade700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      ),
    );
  }

  Widget _buildNotificationCard(
    AppNotification notification,
    NotificationProvider provider,
    bool isBangla,
  ) {
    final color = _getNotificationColor(notification.type);
    final icon = _getNotificationIcon(notification.type);
    final isRead = notification.isRead;

    return InkWell(
      onTap: () {
        if (!isRead) {
          provider.markAsRead(notification.id, token: _resolveAuthToken());
        }
        _showNotificationDetailSheet(notification, provider, isBangla);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isRead
              ? Colors.white
              : _primaryGreen.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isRead
                ? Colors.grey.shade200
                : _primaryGreen.withValues(alpha: 0.4),
            width: isRead ? 1 : 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isRead ? 0.02 : 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon container
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: GoogleFonts.outfit(
                            fontWeight:
                                isRead ? FontWeight.w600 : FontWeight.bold,
                            fontSize: 14,
                            color: isRead ? Colors.black87 : _darkGreen,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatTime(notification.createdAt),
                        style: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.message,
                    style: TextStyle(
                      color: isRead ? Colors.grey.shade700 : Colors.black87,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (notification.imageUrl != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        notification.imageUrl!,
                        height: 110,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),

                  // Bottom Tags Row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          notification.type.name.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: color,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (!isRead)
                        InkWell(
                          onTap: () => provider.markAsRead(
                            notification.id,
                            token: _resolveAuthToken(),
                          ),
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _primaryGreen.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: _primaryGreen,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isBangla ? 'পঠিত করুন' : 'MARK READ',
                                  style: const TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    color: _primaryGreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.done_all_rounded,
                              size: 13,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              isBangla ? 'পঠিত' : 'READ',
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationDetailSheet(
    AppNotification notification,
    NotificationProvider provider,
    bool isBangla,
  ) {
    final color = _getNotificationColor(notification.type);
    final icon = _getNotificationIcon(notification.type);
    final isRead = notification.isRead;
    final canOpenTarget = NotificationNavigationHelper.canNavigate(
      notification.metadata,
      type: notification.type,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notification.title,
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a')
                                .format(notification.createdAt),
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (notification.imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      notification.imageUrl!,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(
                    notification.message,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (!isRead) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _primaryGreen,
                            side: const BorderSide(color: _primaryGreen),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                          ),
                          label: Text(isBangla ? 'পঠিত করুন' : 'Mark Read'),
                          onPressed: () {
                            provider.markAsRead(
                              notification.id,
                              token: _resolveAuthToken(),
                            );
                            Navigator.pop(ctx);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (canOpenTarget) ...[
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryGreen,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(
                            isBangla ? 'বিস্তারিত দেখুন' : 'View Details',
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            NotificationNavigationHelper.handlePayload(
                              notification.metadata ?? const <String, dynamic>{},
                              context: context,
                              type: notification.type,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey.shade700,
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(isBangla ? 'বন্ধ করুন' : 'Close'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTopicPreferencesSheet(bool isBangla) {
    final service = NotificationService();
    final selectedTopics = Set<String>.from(service.subscribedTopics);
    bool pushEnabled = service.notificationsEnabled;
    bool isSaving = false;

    const availableTopics = <Map<String, String>>[
      {
        'id': NotificationService.marketAlertsTopic,
        'titleEn': 'Market & Price Alerts',
        'titleBn': 'বাজার ও মূল্য সতর্কতা',
        'descEn': 'Fresh harvests, price movements, and market announcements',
        'descBn': 'নতুন ফসল, মূল্য পরিবর্তন এবং বাজারের ঘোষণা',
      },
      {
        'id': NotificationService.riceBidsTopic,
        'titleEn': 'Rice & Grain Bids',
        'titleBn': 'ধান ও শস্যের বিড',
        'descEn': 'Live auction bids and bulk demand alerts for rice & grains',
        'descBn': 'ধান ও শস্যের লাইভ নিলাম ও চাহিদার আপডেট',
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isBangla
                          ? 'নোটিফিকেশন পছন্দসমূহ'
                          : 'Notification Preferences',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isBangla
                          ? 'কোন ধরনের পুশ নোটিফিকেশন পেতে চান তা নির্বাচন করুন'
                          : 'Choose which real-time alerts and topics you want to receive',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isBangla ? 'পুশ নোটিফিকেশন চালু' : 'Push Notifications',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: pushEnabled,
                      activeColor: _primaryGreen,
                      onChanged: (v) => setSheetState(() => pushEnabled = v),
                    ),
                    const Divider(),
                    ...availableTopics.map((topic) {
                      final id = topic['id']!;
                      final checked = selectedTopics.contains(id);
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: _primaryGreen,
                        value: pushEnabled && checked,
                        onChanged: pushEnabled
                            ? (val) {
                                setSheetState(() {
                                  if (val == true) {
                                    selectedTopics.add(id);
                                  } else {
                                    selectedTopics.remove(id);
                                  }
                                });
                              }
                            : null,
                        title: Text(
                          isBangla ? topic['titleBn']! : topic['titleEn']!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          isBangla ? topic['descBn']! : topic['descEn']!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: isSaving
                            ? null
                            : () async {
                                setSheetState(() => isSaving = true);
                                final messenger = ScaffoldMessenger.of(context);
                                final userId = context
                                    .read<AuthProvider>()
                                    .currentUser
                                    ?.id;
                                final token = _resolveAuthToken();
                                await service.setNotificationsEnabled(
                                  pushEnabled,
                                  userId: userId,
                                  authToken: token,
                                );
                                final ok =
                                    await service.updateTopicSubscriptions(
                                  selectedTopics.toList(),
                                  userId: userId,
                                  authToken: token,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      ok
                                          ? (isBangla
                                              ? 'পছন্দসমূহ সংরক্ষিত হয়েছে'
                                              : 'Notification preferences updated')
                                          : (isBangla
                                              ? 'স্থানীয়ভাবে সংরক্ষিত হয়েছে'
                                              : 'Preferences saved locally'),
                                    ),
                                    backgroundColor: _primaryGreen,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(isBangla ? 'সংরক্ষণ করুন' : 'Save Preferences'),
                      ),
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

  IconData _getNotificationIcon(NotificationType type) {
    switch (type) {
      case NotificationType.order:
        return Icons.shopping_bag_outlined;
      case NotificationType.payment:
        return Icons.account_balance_wallet_outlined;
      case NotificationType.bid:
        return Icons.gavel_rounded;
      case NotificationType.negotiation:
        return Icons.handshake_outlined;
      case NotificationType.demand:
        return Icons.campaign_rounded;
      case NotificationType.group:
        return Icons.group_work_rounded;
      case NotificationType.promo:
        return Icons.local_offer_outlined;
      case NotificationType.system:
        return Icons.settings_suggest_rounded;
      case NotificationType.alert:
        return Icons.notifications_active_outlined;
    }
  }

  Color _getNotificationColor(NotificationType type) {
    switch (type) {
      case NotificationType.order:
        return const Color(0xFF1565C0);
      case NotificationType.payment:
        return const Color(0xFF2E7D32);
      case NotificationType.bid:
        return const Color(0xFF00897B);
      case NotificationType.negotiation:
        return const Color(0xFF0277BD);
      case NotificationType.demand:
        return const Color(0xFFE65100);
      case NotificationType.group:
        return const Color(0xFF6A1B9A);
      case NotificationType.promo:
        return const Color(0xFF8E24AA);
      case NotificationType.system:
        return Colors.blueGrey;
      case NotificationType.alert:
        return Colors.amber.shade900;
    }
  }

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inSeconds < 60) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    }
    return DateFormat('dd MMM').format(date);
  }
}
