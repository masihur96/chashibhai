import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../features/account/presentation/state/app_state_provider.dart';
import '../../features/account/presentation/views/profile_screen.dart';
import '../../features/account/presentation/views/settings_screen.dart';
import '../../features/account/presentation/views/terms_and_conditions_screen.dart';
import '../../features/admin/presentation/views/analytics_screen.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/widgets/auth_dialog.dart';
import '../../features/buyer/presentation/views/orders_screen.dart';
import '../../features/buyer/presentation/views/directory_screen.dart';
import '../../features/buyer/presentation/views/my_bids_screen.dart';
import '../../features/buyer/presentation/views/my_demands_screen.dart';
import '../../features/buyer/presentation/views/negotiations_list_screen.dart';
import '../../features/buyer/presentation/views/post_demand_screen.dart';
import '../../features/farmer/presentation/views/add_product_screen.dart';
import '../../features/farmer/presentation/views/farmer_earnings_escrow_screen.dart';
import '../../features/group/presentation/views/groups_list_screen.dart';
import '../../features/wallet/presentation/views/transactions_screen.dart';
import '../../features/wallet/presentation/views/wallet_screen.dart';
import '../../main.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';
import '../utils/auth_guard.dart';
import '../utils/localization.dart';
import 'language_toggle_button.dart';

class AppDrawer extends StatelessWidget {
  final String? userName;
  final String? userPhone;
  final String? avatarUrl;
  final VoidCallback? onLogout;

  const AppDrawer({
    super.key,
    this.userName,
    this.userPhone,
    this.avatarUrl,
    this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    final isGuest = user == null;
    final activeBrowseRole = authProvider.browseRole;
    final String name =
        userName ??
        (isGuest
            ? (languageCode == 'bn' ? 'অতিথি ব্যবহারকারী' : 'Guest Browser')
            : (user.name.isNotEmpty && user.name != 'User'
                  ? user.name
                  : (user.phone.isNotEmpty
                        ? user.phone
                        : (languageCode == 'bn' ? 'ব্যবহারকারী' : 'User'))));
    final String phone = userPhone ?? user?.phone ?? '';
    final String? avatar = avatarUrl ?? user?.avatarUrl;

    String roleName;
    if (isGuest) {
      roleName = activeBrowseRole == UserRole.farmer
          ? 'GUEST • SELLER VIEW'
          : 'GUEST • BUYER VIEW';
    } else {
      roleName = 'buyer'.tr(languageCode);
      if (user.role == UserRole.farmer) {
        roleName = 'farmer'.tr(languageCode);
      } else if (user.role == UserRole.admin) {
        roleName = 'Admin';
      }
    }

    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(color: theme.primaryColor),
            accountName: Text(
              name,
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            accountEmail: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (phone.isNotEmpty)
                  Text(
                    phone,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    roleName.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              backgroundImage: (avatar != null && avatar.isNotEmpty)
                  ? NetworkImage(avatar)
                  : null,
              child: (avatar == null || avatar.isEmpty)
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: TextStyle(
                        fontSize: 26,
                        color: theme.primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            onDetailsPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: Text('home'.tr(languageCode)),
                  onTap: () => Navigator.pop(context),
                ),
                // ListTile(
                //   leading: const Icon(
                //     Icons.bar_chart_rounded,
                //     color: AppColors.primary,
                //   ),
                //   title: const Text('Analytics'),
                //   onTap: () {
                //     Navigator.pop(context);
                //     Navigator.push(
                //       context,
                //       MaterialPageRoute(
                //         builder: (_) => const AnalyticsScreen(),
                //       ),
                //     );
                //   },
                // ),
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Buying Groups'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const GroupsListScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.people_outline_rounded),
                  title: Text(
                    user?.role == UserRole.farmer
                        ? 'Buyers'
                        : 'Farmers',
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      actionName: 'browse verified users directory',
                    );
                    if (!ok || !context.mounted) return;
                    final role =
                        context.read<AuthProvider>().currentUser?.role;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DirectoryScreen(
                          showBuyers: role == UserRole.farmer,
                        ),
                      ),
                    );
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                _sectionLabel('Buyer Options'),
                ListTile(
                  leading: const Icon(
                    Icons.campaign_outlined,
                    color: Color(0xFFE65100),
                  ),
                  title: const Text('Post Demand'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      requiredRole: UserRole.buyer,
                      actionName: 'post a new demand',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PostDemandScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.assignment_outlined),
                  title: const Text('My Demands'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      requiredRole: UserRole.buyer,
                      actionName: 'view your demands',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyDemandsScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: const Text('My Bids'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      requiredRole: UserRole.buyer,
                      actionName: 'view your bids',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MyBidsScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text('orders'.tr(languageCode)),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const OrdersScreen(),
                      ),
                    );
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                _sectionLabel('Seller Options'),
                ListTile(
                  leading: const Icon(
                    Icons.add_box_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Add Product'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      requiredRole: UserRole.farmer,
                      actionName: 'add a new product listing',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddProductScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.handshake_outlined),
                  title: const Text('Negotiations'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      actionName: 'view your negotiations',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NegotiationsListScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.payments_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Earnings & Escrow'),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      requiredRole: UserRole.farmer,
                      actionName: 'view farmer earnings and escrow',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FarmerEarningsEscrowScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: Text('wallet'.tr(languageCode)),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      actionName: 'access your wallet',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WalletScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: Text('transactions'.tr(languageCode)),
                  onTap: () async {
                    Navigator.pop(context);
                    final ok = await AuthGuard.ensureAuthenticated(
                      context,
                      actionName: 'view your transactions',
                    );
                    if (!ok || !context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TransactionsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text('profile'.tr(languageCode)),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text('settings'.tr(languageCode)),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: const Text('Terms & Conditions'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TermsAndConditionsScreen(),
                      ),
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.language_rounded, color: Colors.grey),
                          const SizedBox(width: 16),
                          Text(
                            'language'.tr(languageCode),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const LanguageToggleButton(compact: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (isGuest)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    AuthDialog.show(
                      context,
                      suggestedRole: activeBrowseRole == UserRole.farmer
                          ? 'FARMER'
                          : 'BUYER',
                    );
                  },
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: Text('login_or_register'.tr(languageCode)),
                ),
              ),
            )
          else
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(
                'logout'.tr(languageCode),
                style: const TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(context);
                if (onLogout != null) {
                  onLogout!();
                } else {
                  await authProvider.logout();
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const RoleWrapper()),
                      (route) => false,
                    );
                  }
                }
              },
            ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
