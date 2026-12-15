import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../features/account/presentation/state/app_state_provider.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/views/login_screen.dart';
import '../../features/auth/presentation/views/register_screen.dart';
import '../models/models.dart';
import '../theme/app_colors.dart';

/// Central authentication and role guard for user-required Buyer & Seller actions.
///
/// Allows unauthenticated users to browse Buyer and Seller UIs freely, and prompts
/// for Login or Register only when they attempt an action that requires an account
/// (or a specific Buyer/Seller role).
class AuthGuard {
  AuthGuard._();

  static String _roleLabel(UserRole role, String languageCode) {
    if (languageCode == 'bn') {
      switch (role) {
        case UserRole.farmer:
          return 'বিক্রেতা (কৃষক)';
        case UserRole.buyer:
          return 'ক্রেতা (পাইকারি)';
        case UserRole.admin:
          return 'অ্যাডমিন';
      }
    }
    switch (role) {
      case UserRole.farmer:
        return 'Seller (Farmer)';
      case UserRole.buyer:
        return 'Buyer';
      case UserRole.admin:
        return 'Admin';
    }
  }

  static T? _tryRead<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  /// Ensures the user is authenticated (and optionally matches [requiredRole]).
  /// Returns `true` if the action can proceed, or `false` if cancelled/blocked.
  static Future<bool> ensureAuthenticated(
    BuildContext context, {
    UserRole? requiredRole,
    String? actionName,
  }) async {
    final authProvider = _tryRead<AuthProvider>(context);
    if (authProvider == null) return true;
    final currentUser = authProvider.currentUser;

    if (currentUser == null) {
      final loggedIn = await _showAuthPromptSheet(
        context,
        requiredRole: requiredRole,
        actionName: actionName,
      );
      if (loggedIn != true || !context.mounted) return false;

      final updatedUser = _tryRead<AuthProvider>(context)?.currentUser;
      if (updatedUser == null) return false;

      if (requiredRole != null &&
          updatedUser.role != requiredRole &&
          updatedUser.role != UserRole.admin) {
        final lang = _tryRead<AppStateProvider>(context)?.appLocale ?? 'en';
        final needed = _roleLabel(requiredRole, lang);
        final actual = _roleLabel(updatedUser.role, lang);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              lang == 'bn'
                  ? 'এই কাজের জন্য $needed অ্যাকাউন্ট প্রয়োজন (আপনি $actual হিসেবে লগইন করেছেন)।'
                  : 'This action requires a $needed account (signed in as $actual).',
            ),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return false;
      }
      return true;
    }

    if (requiredRole != null &&
        currentUser.role != requiredRole &&
        currentUser.role != UserRole.admin) {
      final switched = await _showRoleMismatchSheet(
        context,
        currentRole: currentUser.role,
        requiredRole: requiredRole,
        actionName: actionName,
      );
      if (switched != true || !context.mounted) return false;

      final updatedUser = _tryRead<AuthProvider>(context)?.currentUser;
      return updatedUser != null &&
          (updatedUser.role == requiredRole ||
              updatedUser.role == UserRole.admin);
    }

    return true;
  }

  static Future<bool?> _showAuthPromptSheet(
    BuildContext context, {
    UserRole? requiredRole,
    String? actionName,
  }) {
    final lang = _tryRead<AppStateProvider>(context)?.appLocale ?? 'en';
    final isBn = lang == 'bn';
    final roleText = requiredRole != null ? _roleLabel(requiredRole, lang) : null;
    final initialRegisterRole =
        requiredRole == UserRole.farmer ? 'FARMER' : 'BUYER';

    final title = isBn ? 'লগইন বা নিবন্ধন প্রয়োজন' : 'Login or Register Required';
    final subtitle = isBn
        ? '${actionName ?? 'এই কাজটি করতে'} অনুগ্রহ করে আপনার অ্যাকাউন্টে লগইন বা নিবন্ধন করুন${roleText != null ? ' ($roleText)' : ''}।'
        : 'Please login or register${roleText != null ? ' as a $roleText' : ''} to ${actionName ?? 'continue with this action'}.';

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_person_rounded,
                    color: AppColors.primary,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push<bool>(
                        sheetCtx,
                        MaterialPageRoute(
                          builder: (_) => LoginScreen(
                            returnToCaller: true,
                            suggestedRole: requiredRole != null
                                ? initialRegisterRole
                                : null,
                          ),
                        ),
                      );
                      if (sheetCtx.mounted && result == true) {
                        Navigator.pop(sheetCtx, true);
                      }
                    },
                    icon: const Icon(Icons.login_rounded, size: 20),
                    label: Text(
                      isBn ? 'লগইন করুন' : 'Login',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push<bool>(
                        sheetCtx,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(
                            returnToCaller: true,
                            initialRole: initialRegisterRole,
                          ),
                        ),
                      );
                      if (sheetCtx.mounted && result == true) {
                        Navigator.pop(sheetCtx, true);
                      }
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: Text(
                      isBn
                          ? 'নতুন অ্যাকাউন্ট তৈরি করুন'
                          : 'Register${roleText != null ? ' as $roleText' : ''}',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx, false),
                  child: Text(
                    isBn ? 'ব্রাউজিং চালিয়ে যান' : 'Continue Browsing',
                    style: GoogleFonts.outfit(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<bool?> _showRoleMismatchSheet(
    BuildContext context, {
    required UserRole currentRole,
    required UserRole requiredRole,
    String? actionName,
  }) {
    final lang = _tryRead<AppStateProvider>(context)?.appLocale ?? 'en';
    final isBn = lang == 'bn';
    final currentLabel = _roleLabel(currentRole, lang);
    final neededLabel = _roleLabel(requiredRole, lang);
    final initialRegisterRole =
        requiredRole == UserRole.farmer ? 'FARMER' : 'BUYER';

    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    color: Colors.orange.shade800,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isBn ? '$neededLabel অ্যাকাউন্ট প্রয়োজন' : '$neededLabel Account Required',
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isBn
                      ? 'আপনি বর্তমানে $currentLabel হিসেবে লগইন আছেন। ${actionName ?? 'এই কাজটি করতে'} একটি $neededLabel অ্যাকাউন্ট দিয়ে লগইন বা নিবন্ধন করুন।'
                      : 'You are currently signed in as a $currentLabel. Please login or register with a $neededLabel account to ${actionName ?? 'perform this action'}.',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push<bool>(
                        sheetCtx,
                        MaterialPageRoute(
                          builder: (_) => LoginScreen(
                            returnToCaller: true,
                            suggestedRole: initialRegisterRole,
                          ),
                        ),
                      );
                      if (sheetCtx.mounted && result == true) {
                        Navigator.pop(sheetCtx, true);
                      }
                    },
                    icon: const Icon(Icons.login_rounded, size: 20),
                    label: Text(
                      isBn ? 'অন্য অ্যাকাউন্টে লগইন' : 'Login with $neededLabel Account',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push<bool>(
                        sheetCtx,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(
                            returnToCaller: true,
                            initialRole: initialRegisterRole,
                          ),
                        ),
                      );
                      if (sheetCtx.mounted && result == true) {
                        Navigator.pop(sheetCtx, true);
                      }
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: Text(
                      isBn ? '$neededLabel হিসেবে নিবন্ধন' : 'Register as $neededLabel',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(sheetCtx, false),
                  child: Text(
                    isBn ? 'বাতিল' : 'Cancel',
                    style: GoogleFonts.outfit(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
