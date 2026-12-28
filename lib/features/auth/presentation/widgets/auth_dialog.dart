import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/mock_data.dart';
import '../../../../core/models/models.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/localization.dart';
import '../../../../core/widgets/language_toggle_button.dart';
import '../../../../main.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../providers/auth_provider.dart';

enum _AuthStep { phone, login, register }

class AuthDialog extends StatefulWidget {
  final String? suggestedRole;
  final UserRole? requiredRole;
  final UserRole? mismatchCurrentRole;
  final String? actionName;
  final bool allowRoleSelection;

  const AuthDialog({
    super.key,
    this.suggestedRole,
    this.requiredRole,
    this.mismatchCurrentRole,
    this.actionName,
    this.allowRoleSelection = true,
  });

  /// Opens the unified authentication dialog and returns `true` if the user
  /// completed login or registration, or `false` if dismissed/cancelled.
  static Future<bool> show(
    BuildContext context, {
    String? suggestedRole,
    UserRole? requiredRole,
    UserRole? mismatchCurrentRole,
    String? actionName,
    bool? allowRoleSelection,
  }) async {
    final authProvider = _tryReadAuth(context);
    authProvider?.clearError();

    final effectiveSuggestedRole = suggestedRole ??
        _roleToApiValue(requiredRole) ??
        _roleToApiValue(authProvider?.browseRole);

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AuthDialog(
        suggestedRole: effectiveSuggestedRole,
        requiredRole: requiredRole,
        mismatchCurrentRole: mismatchCurrentRole,
        actionName: actionName,
        allowRoleSelection: allowRoleSelection ?? (requiredRole == null),
      ),
    );

    if (result == true && context.mounted) {
      final resolvedProvider = authProvider ?? _tryReadAuth(context);
      if (resolvedProvider?.userRole == UserRole.admin && requiredRole == null) {
        RoleWrapper.navigate(context, UserRole.admin);
      }
    }

    return result == true;
  }

  static String? _roleToApiValue(UserRole? role) {
    if (role == UserRole.farmer) return 'FARMER';
    if (role == UserRole.buyer) return 'BUYER';
    return null;
  }

  static AuthProvider? _tryReadAuth(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  static final RegExp _bdPhoneRegex = RegExp(r'^(?:\+88)?01[3-9]\d{8}$');

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  _AuthStep _step = _AuthStep.phone;
  late String _selectedRole;
  String? _pendingPhone;
  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedRole = _resolveInitialRole();
  }

  String _resolveInitialRole() {
    if (widget.requiredRole == UserRole.farmer) return 'FARMER';
    if (widget.requiredRole == UserRole.buyer) return 'BUYER';
    final suggested = widget.suggestedRole?.trim().toUpperCase();
    if (suggested == 'FARMER' || suggested == 'BUYER') {
      return suggested!;
    }
    try {
      final browseRole = Provider.of<AuthProvider>(context, listen: false).browseRole;
      if (browseRole == UserRole.farmer) return 'FARMER';
    } catch (_) {}
    return 'BUYER';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _normalizePhoneInput(String input) {
    return input.replaceAll(RegExp(r'[\s-]+'), '').trim();
  }

  String _roleLabel(UserRole role, String languageCode) {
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

  String _apiRoleLabel(String apiRole, String languageCode) {
    return apiRole == 'FARMER'
        ? _roleLabel(UserRole.farmer, languageCode)
        : _roleLabel(UserRole.buyer, languageCode);
  }

  void _backToPhoneStep() {
    if (_isSubmitting) return;
    context.read<AuthProvider>().clearError();
    _passwordController.clear();
    _nameController.clear();
    setState(() {
      _step = _AuthStep.phone;
      _obscurePassword = true;
      _formKey.currentState?.reset();
    });
  }

  void _showSuccessSnackBar(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleCheckPhone(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) return;

    authProvider.clearError();
    if (!_formKey.currentState!.validate()) return;

    final phone = _normalizePhoneInput(_phoneController.text);

    setState(() => _isSubmitting = true);

    try {
      final exists = await authProvider.checkPhoneRegistered(phone);
      if (!mounted || exists == null) return;

      _passwordController.clear();
      _nameController.clear();

      setState(() {
        _pendingPhone = phone;
        _obscurePassword = true;
        if (exists) {
          _step = _AuthStep.login;
        } else {
          _selectedRole = _resolveInitialRole();
          _step = _AuthStep.register;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleLogin(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) return;

    authProvider.clearError();
    if (!_formKey.currentState!.validate()) return;

    final phone = _normalizePhoneInput(_pendingPhone ?? _phoneController.text);
    final password = _passwordController.text;

    setState(() => _isSubmitting = true);

    try {
      final success = await authProvider.login(
        phone: phone,
        password: password,
      );

      if (!mounted) return;

      if (success) {
        _showSuccessSnackBar('login_success'.tr(languageCode));
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleCompleteRegistration(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) return;

    authProvider.clearError();
    if (!_formKey.currentState!.validate()) return;

    final phone = _normalizePhoneInput(_pendingPhone ?? _phoneController.text);
    final password = _passwordController.text;

    setState(() => _isSubmitting = true);

    try {
      final success = await authProvider.register(
        name: _nameController.text.trim(),
        phone: phone,
        password: password,
        role: _selectedRole,
      );

      if (!mounted) return;

      if (success) {
        _showSuccessSnackBar('registration_success'.tr(languageCode));
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleBiometricLogin(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    final authenticated = await authProvider.authenticateWithBiometrics(
      languageCode,
    );
    if (!mounted) return;
    if (authenticated) {
      authProvider.setCurrentUser(MockData.currentUser);
      _showSuccessSnackBar('login_success_biometric'.tr(languageCode));
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final authProvider = context.watch<AuthProvider>();
    final isLoading = authProvider.isLoading || _isSubmitting;
    final isBn = languageCode == 'bn';

    final isMismatch =
        widget.mismatchCurrentRole != null && widget.requiredRole != null;
    final isGuardedAction =
        !isMismatch &&
        (widget.actionName != null || widget.requiredRole != null);

    final roleTitle = _selectedRole == 'FARMER'
        ? 'farmer'.tr(languageCode)
        : 'buyer'.tr(languageCode);

    final canSelectRole =
        widget.allowRoleSelection && widget.requiredRole == null;

    final String headerTitle;
    final String headerSubtitle;
    if (_step == _AuthStep.register) {
      headerTitle = 'complete_registration'.tr(languageCode);
      final dynamicRoleText = _apiRoleLabel(_selectedRole, languageCode);
      headerSubtitle = canSelectRole
          ? 'complete_registration_subtitle'.tr(languageCode)
          : (isBn
                ? 'নতুন নম্বর! "$dynamicRoleText" হিসেবে নিবন্ধন করতে আপনার পুরো নাম ও পাসওয়ার্ড দিন।'
                : 'New phone number! Enter your full name and password to register as a $dynamicRoleText.');
    } else if (_step == _AuthStep.login) {
      headerTitle = 'login_button'.tr(languageCode);
      headerSubtitle = isBn
          ? 'অ্যাকাউন্ট পাওয়া গেছে! লগইন করতে আপনার পাসওয়ার্ড দিন।'
          : 'Account found! Enter your password to sign in.';
    } else if (isMismatch) {
      final neededLabel = _roleLabel(widget.requiredRole!, languageCode);
      final currentLabel = _roleLabel(widget.mismatchCurrentRole!, languageCode);
      headerTitle = isBn
          ? '$neededLabel অ্যাকাউন্ট প্রয়োজন'
          : '$neededLabel Account Required';
      headerSubtitle = isBn
          ? 'আপনি বর্তমানে $currentLabel হিসেবে লগইন আছেন। ${widget.actionName ?? 'এই কাজটি করতে'} একটি $neededLabel অ্যাকাউন্ট দিয়ে লগইন বা নিবন্ধন করতে আপনার ফোন নম্বর দিন।'
          : 'You are signed in as a $currentLabel. Enter your phone number to sign in or create a $neededLabel account to ${widget.actionName ?? 'continue'}.';
    } else if (isGuardedAction) {
      final roleText = widget.requiredRole != null
          ? _roleLabel(widget.requiredRole!, languageCode)
          : null;
      headerTitle = isBn
          ? 'লগইন বা নিবন্ধন প্রয়োজন'
          : 'Login or Register Required';
      headerSubtitle = isBn
          ? '${widget.actionName ?? 'এই কাজটি করতে'} আপনার ফোন নম্বর দিন${roleText != null ? ' ($roleText)' : ''}। অ্যাকাউন্ট থাকলে লগইন এবং নতুন হলে নিবন্ধন করতে পারবেন।'
          : 'Enter your phone number${roleText != null ? ' for a $roleText account' : ''} to ${widget.actionName ?? 'continue'}.';
    } else {
      headerTitle = 'login_or_register'.tr(languageCode);
      headerSubtitle = isBn
          ? 'শুরু করতে আপনার ফোন নম্বর দিন। অ্যাকাউন্ট থাকলে পাসওয়ার্ড দিয়ে লগইন, আর নতুন হলে নাম ও পাসওয়ার্ড দিয়ে নিবন্ধন করতে পারবেন।'
          : 'Enter your phone number to continue. Existing accounts sign in with a password; new numbers register with name & password.';
    }

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Bar: Language Toggle (or Back) + Close
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_step != _AuthStep.phone)
                      TextButton.icon(
                        onPressed: isLoading ? null : _backToPhoneStep,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: Text(
                          'edit_phone'.tr(languageCode),
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                    else
                      const LanguageToggleButton(compact: true),
                    IconButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              authProvider.clearError();
                              Navigator.pop(context, false);
                            },
                      icon: const Icon(Icons.close_rounded),
                      tooltip: isBn ? 'বন্ধ করুন' : 'Close',
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Header Icon
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMismatch
                          ? Colors.orange.shade50
                          : AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _step == _AuthStep.register
                          ? Icons.person_add_alt_1_rounded
                          : (_step == _AuthStep.login
                                ? Icons.lock_open_rounded
                                : (isMismatch
                                      ? Icons.swap_horiz_rounded
                                      : (isGuardedAction
                                            ? Icons.lock_person_rounded
                                            : Icons.eco_rounded))),
                      color: isMismatch
                          ? Colors.orange.shade800
                          : AppColors.primary,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Title & Informative Subtitle
                Text(
                  headerTitle,
                  style: GoogleFonts.outfit(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isMismatch
                        ? Colors.orange.shade900
                        : const Color(0xFF1B5E20),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  headerSubtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),

                // Context Role Chip on Step 1 when requiredRole is specified
                if (_step == _AuthStep.phone &&
                    widget.requiredRole != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isMismatch
                            ? Colors.orange.shade50
                            : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isMismatch
                              ? Colors.orange.shade200
                              : const Color(0xFF2E7D32).withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.requiredRole == UserRole.farmer
                                ? Icons.agriculture_rounded
                                : Icons.storefront_rounded,
                            size: 15,
                            color: isMismatch
                                ? Colors.orange.shade800
                                : const Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isBn
                                ? 'ভূমিকা: ${_roleLabel(widget.requiredRole!, languageCode)}'
                                : 'Role: ${_roleLabel(widget.requiredRole!, languageCode)}',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isMismatch
                                  ? Colors.orange.shade900
                                  : const Color(0xFF1B5E20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),

                // Error Banner
                if (authProvider.errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: Colors.red.shade700,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            authProvider.errorMessage!,
                            style: TextStyle(
                              color: Colors.red.shade900,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                if (_step == _AuthStep.phone) ...[
                  // Step 1: Phone Number only -> check availability in DB
                  _buildPhoneField(
                    languageCode: languageCode,
                    isLoading: isLoading,
                    onSubmitted: (_) => _handleCheckPhone(languageCode),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleCheckPhone(languageCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        disabledBackgroundColor:
                            const Color(0xFF2E7D32).withValues(alpha: 0.6),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              'continue_button'.tr(languageCode),
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  if (authProvider.biometricEnabled) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: Text(
                        'or'.tr(languageCode),
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: isLoading
                            ? null
                            : () => _handleBiometricLogin(languageCode),
                        icon: const Icon(Icons.fingerprint_rounded, size: 20),
                        label: Text('login_biometric'.tr(languageCode)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2E7D32),
                          side: const BorderSide(color: Color(0xFF2E7D32)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ] else if (_step == _AuthStep.login) ...[
                  // Step 2a: Existing Phone -> Password + Login
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9).withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.phone_android_rounded,
                          color: Color(0xFF2E7D32),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'registering_for_phone'.tr(languageCode),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              Text(
                                _pendingPhone ?? _phoneController.text,
                                style: GoogleFonts.outfit(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1B5E20),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildPasswordField(
                    languageCode: languageCode,
                    isLoading: isLoading,
                    autofocus: true,
                    onSubmitted: (_) => _handleLogin(languageCode),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleLogin(languageCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        disabledBackgroundColor:
                            const Color(0xFF2E7D32).withValues(alpha: 0.6),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              'login_button'.tr(languageCode),
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ] else ...[
                  // Step 2b: New Phone -> Full Name + Password + Register
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9).withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.phone_android_rounded,
                          color: Color(0xFF2E7D32),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'registering_for_phone'.tr(languageCode),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              Text(
                                _pendingPhone ?? _phoneController.text,
                                style: GoogleFonts.outfit(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1B5E20),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFF2E7D32).withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _selectedRole == 'FARMER'
                                    ? Icons.agriculture_rounded
                                    : Icons.storefront_rounded,
                                size: 14,
                                color: const Color(0xFF2E7D32),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                roleTitle,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1B5E20),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canSelectRole) ...[
                    const SizedBox(height: 16),
                    _buildRoleSelector(
                      languageCode: languageCode,
                      isLoading: isLoading,
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameController,
                    enabled: !isLoading,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration(
                      labelText: 'full_name'.tr(languageCode),
                      hintText: 'full_name_hint'.tr(languageCode),
                      prefixIcon: Icons.person_outline_rounded,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().length < 2) {
                        return 'enter_name'.tr(languageCode);
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildPasswordField(
                    languageCode: languageCode,
                    isLoading: isLoading,
                    onSubmitted: (_) => _handleCompleteRegistration(languageCode),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleCompleteRegistration(languageCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        disabledBackgroundColor:
                            const Color(0xFF2E7D32).withValues(alpha: 0.6),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text(
                              '${'register_button'.tr(languageCode)} ($roleTitle)',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],

                if (isGuardedAction || isMismatch) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: isLoading
                          ? null
                          : () {
                              authProvider.clearError();
                              Navigator.pop(context, false);
                            },
                      child: Text(
                        isMismatch
                            ? (isBn ? 'বাতিল' : 'Cancel')
                            : (isBn
                                  ? 'ব্রাউজিং চালিয়ে যান'
                                  : 'Continue Browsing'),
                        style: GoogleFonts.outfit(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleSelector({
    required String languageCode,
    required bool isLoading,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'select_role'.tr(languageCode),
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1B5E20),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildRoleOptionCard(
                roleValue: 'BUYER',
                title: 'buyer'.tr(languageCode),
                subtitle: 'buyer_desc'.tr(languageCode),
                icon: Icons.storefront_rounded,
                accentColor: const Color(0xFFE65100),
                isSelected: _selectedRole == 'BUYER',
                isLoading: isLoading,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildRoleOptionCard(
                roleValue: 'FARMER',
                title: 'farmer'.tr(languageCode),
                subtitle: 'farmer_desc'.tr(languageCode),
                icon: Icons.agriculture_rounded,
                accentColor: const Color(0xFF2E7D32),
                isSelected: _selectedRole == 'FARMER',
                isLoading: isLoading,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRoleOptionCard({
    required String roleValue,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required bool isSelected,
    required bool isLoading,
  }) {
    return InkWell(
      onTap: isLoading
          ? null
          : () {
              if (_selectedRole == roleValue) return;
              setState(() => _selectedRole = roleValue);
            },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.08)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? accentColor : Colors.grey.shade300,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? accentColor.withValues(alpha: 0.14)
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: isSelected ? accentColor : Colors.grey.shade600,
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: isSelected ? accentColor : Colors.grey.shade400,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: isSelected ? accentColor : const Color(0xFF1A1F1C),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneField({
    required String languageCode,
    required bool isLoading,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      controller: _phoneController,
      enabled: !isLoading,
      autofocus: true,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: onSubmitted,
      decoration: _inputDecoration(
        labelText: 'phone_number'.tr(languageCode),
        hintText: 'phone_hint'.tr(languageCode),
        prefixIcon: Icons.phone_outlined,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'enter_phone'.tr(languageCode);
        }
        final clean = _normalizePhoneInput(value);
        if (!_bdPhoneRegex.hasMatch(clean)) {
          return 'valid_bd_phone'.tr(languageCode);
        }
        return null;
      },
    );
  }

  Widget _buildPasswordField({
    required String languageCode,
    required bool isLoading,
    bool autofocus = false,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      controller: _passwordController,
      enabled: !isLoading,
      autofocus: autofocus,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: onSubmitted,
      decoration: _inputDecoration(
        labelText: 'password'.tr(languageCode),
        hintText: 'password_hint'.tr(languageCode),
        prefixIcon: Icons.lock_outline_rounded,
        suffixIcon: IconButton(
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: Colors.grey.shade600,
          ),
          onPressed: () =>
              setState(() => _obscurePassword = !_obscurePassword),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'enter_password'.tr(languageCode);
        }
        if (value.length < 8) {
          return 'password_min_chars'.tr(languageCode);
        }
        return null;
      },
    );
  }

  InputDecoration _inputDecoration({
    required String labelText,
    String? hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: Icon(prefixIcon),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.grey.shade50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
      ),
    );
  }
}
