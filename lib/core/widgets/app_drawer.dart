import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../features/account/presentation/state/app_state_provider.dart';
import '../../features/account/presentation/views/profile_screen.dart';
import '../../features/account/presentation/views/settings_screen.dart';
import '../../features/buyer/presentation/views/negotiations_list_screen.dart';
import '../../features/buyer/presentation/views/my_bids_screen.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/views/login_screen.dart';
import '../../features/auth/presentation/views/register_screen.dart';
import '../../main.dart';
import '../models/models.dart';
import '../utils/auth_guard.dart';
import '../utils/localization.dart';
import 'language_toggle_button.dart';
import 'role_mode_switcher.dart';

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
    final String name = userName ??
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
          // Header showing user data
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(color: theme.primaryColor),
            accountName: Text(
              name,
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            accountEmail: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (phone.isNotEmpty)
                  Text(phone, style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13)),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    roleName.toUpperCase(),
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ],
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              backgroundImage: (avatar != null && avatar.isNotEmpty) ? NetworkImage(avatar) : null,
              child: (avatar == null || avatar.isEmpty)
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: TextStyle(fontSize: 26, color: theme.primaryColor, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            onDetailsPressed: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  languageCode == 'bn' ? 'ভিউ পরিবর্তন' : 'Switch Marketplace UI',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                const RoleModeSwitcher(onDarkBackground: false),
              ],
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.home_outlined),
            title: Text('home'.tr(languageCode)),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: Text('profile'.tr(languageCode)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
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
              Navigator.push(context, MaterialPageRoute(builder: (_) => const NegotiationsListScreen()));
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
              Navigator.push(context, MaterialPageRoute(builder: (_) => const MyBidsScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: Text('settings'.tr(languageCode)),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
            },
          ),
          const Divider(),
          // Language Switch Tile
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.language_rounded, color: Colors.grey),
                    const SizedBox(width: 16),
                    Text(
                      'language'.tr(languageCode),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const LanguageToggleButton(compact: true),
              ],
            ),
          ),
          const Spacer(),
          const Divider(),
          if (isGuest)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(returnToCaller: true),
                          ),
                        );
                      },
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text('login_button'.tr(languageCode)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RegisterScreen(
                              returnToCaller: true,
                              initialRole: activeBrowseRole == UserRole.farmer
                                  ? 'FARMER'
                                  : 'BUYER',
                            ),
                          ),
                        );
                      },
                      child: Text('register_button'.tr(languageCode)),
                    ),
                  ),
                ],
              ),
            )
          else
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text('logout'.tr(languageCode), style: const TextStyle(color: Colors.red)),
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
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
