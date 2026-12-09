import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../features/account/presentation/state/app_state_provider.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';

/// Compact segmented toggle allowing users to switch freely between
/// the Buyer UI and Seller (Farmer) UI without requiring login.
class RoleModeSwitcher extends StatelessWidget {
  final bool onDarkBackground;

  const RoleModeSwitcher({
    super.key,
    this.onDarkBackground = true,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final lang = context.watch<AppStateProvider>().appLocale;
    final activeRole = authProvider.browseRole;
    final isBuyer = activeRole == UserRole.buyer;
    final isBn = lang == 'bn';

    final containerColor = onDarkBackground
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.grey.shade200;
    final borderColor = onDarkBackground
        ? Colors.white.withValues(alpha: 0.25)
        : Colors.grey.shade300;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: containerColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSegment(
            context: context,
            label: isBn ? 'ক্রেতা (Buyer)' : 'Buyer',
            icon: Icons.storefront_rounded,
            isSelected: isBuyer,
            onTap: () => authProvider.setBrowseRole(UserRole.buyer),
          ),
          const SizedBox(width: 4),
          _buildSegment(
            context: context,
            label: isBn ? 'বিক্রেতা (Seller)' : 'Seller',
            icon: Icons.agriculture_rounded,
            isSelected: !isBuyer,
            onTap: () => authProvider.setBrowseRole(UserRole.farmer),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final selectedBg = onDarkBackground ? Colors.white : AppColors.primary;
    final selectedFg = onDarkBackground ? AppColors.primary : Colors.white;
    final unselectedFg =
        onDarkBackground ? Colors.white.withValues(alpha: 0.85) : Colors.grey.shade700;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? selectedFg : unselectedFg,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? selectedFg : unselectedFg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
