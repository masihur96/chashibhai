import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/account/presentation/state/app_state_provider.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/widgets/auth_dialog.dart';
import '../models/models.dart';

/// Central authentication and role guard for user-required Buyer & Seller actions.
///
/// Allows unauthenticated users to browse Buyer and Seller UIs freely, and opens
/// the unified [AuthDialog] when an action requires an account (or a specific
/// Buyer/Seller role).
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

  static void _showWrongRoleSnackBar(
    BuildContext context, {
    required UserRole requiredRole,
    required UserRole actualRole,
  }) {
    final lang = _tryRead<AppStateProvider>(context)?.appLocale ?? 'en';
    final needed = _roleLabel(requiredRole, lang);
    final actual = _roleLabel(actualRole, lang);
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
      final loggedIn = await AuthDialog.show(
        context,
        requiredRole: requiredRole,
        actionName: actionName,
      );
      if (!loggedIn || !context.mounted) return false;

      final updatedUser = _tryRead<AuthProvider>(context)?.currentUser;
      if (updatedUser == null) return false;

      if (requiredRole != null &&
          updatedUser.role != requiredRole &&
          updatedUser.role != UserRole.admin) {
        _showWrongRoleSnackBar(
          context,
          requiredRole: requiredRole,
          actualRole: updatedUser.role,
        );
        return false;
      }
      return true;
    }

    if (requiredRole != null &&
        currentUser.role != requiredRole &&
        currentUser.role != UserRole.admin) {
      final switched = await AuthDialog.show(
        context,
        requiredRole: requiredRole,
        mismatchCurrentRole: currentUser.role,
        actionName: actionName,
      );
      if (!switched || !context.mounted) return false;

      final updatedUser = _tryRead<AuthProvider>(context)?.currentUser;
      if (updatedUser == null) return false;

      if (updatedUser.role != requiredRole &&
          updatedUser.role != UserRole.admin) {
        _showWrongRoleSnackBar(
          context,
          requiredRole: requiredRole,
          actualRole: updatedUser.role,
        );
        return false;
      }
      return true;
    }

    return true;
  }
}
