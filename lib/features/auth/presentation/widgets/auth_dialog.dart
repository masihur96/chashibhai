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
import '../../domain/entities/auth_flow_result.dart';
import '../providers/auth_provider.dart';

enum AuthDialogMode { login, register, completeRegistration }

class AuthDialog extends StatefulWidget {
  final AuthDialogMode initialMode;
  final String? suggestedRole;
  final UserRole? requiredRole;
  final UserRole? mismatchCurrentRole;
  final String? actionName;

  const AuthDialog({
    super.key,
    this.initialMode = AuthDialogMode.login,
    this.suggestedRole,
    this.requiredRole,
    this.mismatchCurrentRole,
    this.actionName,
  });

  /// Opens the unified authentication dialog and returns `true` if the user
  /// completed login or registration, or `false` if dismissed/cancelled.
  static Future<bool> show(
    BuildContext context, {
    AuthDialogMode initialMode = AuthDialogMode.login,
    String? suggestedRole,
    UserRole? requiredRole,
    UserRole? mismatchCurrentRole,
    String? actionName,
  }) async {
    AuthProvider? authProvider;
    try {
      authProvider = Provider.of<AuthProvider>(context, listen: false);
      authProvider.clearError();
    } catch (_) {}

    final effectiveSuggestedRole = suggestedRole ??
        (requiredRole == UserRole.farmer
            ? 'FARMER'
            : (requiredRole == UserRole.buyer ? 'BUYER' : null));

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AuthDialog(
        initialMode: initialMode,
        suggestedRole: effectiveSuggestedRole,
        requiredRole: requiredRole,
        mismatchCurrentRole: mismatchCurrentRole,
        actionName: actionName,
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
  final _confirmPasswordController = TextEditingController();

  late AuthDialogMode _mode;
  late String _selectedRole;
  String? _pendingPhone;
  String? _pendingPassword;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode == AuthDialogMode.completeRegistration
        ? AuthDialogMode.login
        : widget.initialMode;
    final roleUpper = widget.suggestedRole?.trim().toUpperCase();
    _selectedRole =
        (roleUpper == 'FARMER' || roleUpper == 'BUYER') ? roleUpper! : 'FARMER';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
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

  void _switchMode(AuthDialogMode nextMode) {
    if (_isSubmitting || _mode == nextMode) return;
    context.read<AuthProvider>().clearError();
    setState(() {
      _mode = nextMode;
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

  Future<void> _handleLoginContinue(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) return;

    authProvider.clearError();
    if (!_formKey.currentState!.validate()) return;

    final phone = _normalizePhoneInput(_phoneController.text);
    final password = _passwordController.text;

    setState(() => _isSubmitting = true);

    try {
      final result = await authProvider.loginOrRegister(
        phone: phone,
        password: password,
      );

      if (!mounted) return;

      if (result != null && result.requiresRegistration) {
        setState(() {
          _pendingPhone = phone;
          _pendingPassword = password;
          _mode = AuthDialogMode.completeRegistration;
          _isSubmitting = false;
        });
        return;
      }

      if (result != null &&
          (result.status == AuthFlowStatus.loginSuccess ||
              result.status == AuthFlowStatus.registrationSuccess)) {
        _showSuccessSnackBar('login_success'.tr(languageCode));
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleRegisterSubmit(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) return;

    authProvider.clearError();
    if (!_formKey.currentState!.validate()) return;

    final isCompletion = _mode == AuthDialogMode.completeRegistration;
    final phone = isCompletion
        ? _normalizePhoneInput(_pendingPhone ?? _phoneController.text)
        : _normalizePhoneInput(_phoneController.text);
    final password = isCompletion
        ? (_pendingPassword ?? _passwordController.text)
        : _passwordController.text;

    setState(() => _isSubmitting = true);

    try {
      final result = await authProvider.loginOrRegister(
        phone: phone,
        password: password,
        name: _nameController.text.trim(),
        role: _selectedRole,
      );

      if (!mounted) return;

      if (result != null &&
          (result.status == AuthFlowStatus.registrationSuccess ||
              result.status == AuthFlowStatus.loginSuccess)) {
        _showSuccessSnackBar('registration_success'.tr(languageCode));
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _handleDevShortcut(UserRole role) {
    final user = MockData.currentUser.copyWith(role: role);
    context.read<AuthProvider>().setCurrentUser(user);
    Navigator.pop(context, true);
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

    String headerTitle;
    String headerSubtitle;
    if (_mode == AuthDialogMode.completeRegistration) {
      headerTitle = 'complete_registration'.tr(languageCode);
      headerSubtitle = 'complete_registration_subtitle'.tr(languageCode);
    } else if (isMismatch) {
      final neededLabel = _roleLabel(widget.requiredRole!, languageCode);
      final currentLabel = _roleLabel(widget.mismatchCurrentRole!, languageCode);
      headerTitle = isBn
          ? '$neededLabel অ্যাকাউন্ট প্রয়োজন'
          : '$neededLabel Account Required';
      headerSubtitle = isBn
          ? 'আপনি বর্তমানে $currentLabel হিসেবে লগইন আছেন। ${widget.actionName ?? 'এই কাজটি করতে'} একটি $neededLabel অ্যাকাউন্ট দিয়ে লগইন বা নিবন্ধন করুন।'
          : 'You are currently signed in as a $currentLabel. Please login or register with a $neededLabel account to ${widget.actionName ?? 'perform this action'}.';
    } else if (isGuardedAction) {
      final roleText = widget.requiredRole != null
          ? _roleLabel(widget.requiredRole!, languageCode)
          : null;
      headerTitle = isBn
          ? 'লগইন বা নিবন্ধন প্রয়োজন'
          : 'Login or Register Required';
      headerSubtitle = isBn
          ? '${widget.actionName ?? 'এই কাজটি করতে'} অনুগ্রহ করে আপনার অ্যাকাউন্টে লগইন বা নিবন্ধন করুন${roleText != null ? ' ($roleText)' : ''}।'
          : 'Please login or register${roleText != null ? ' as a $roleText' : ''} to ${widget.actionName ?? 'continue with this action'}.';
    } else if (_mode == AuthDialogMode.register) {
      headerTitle = 'create_account'.tr(languageCode);
      headerSubtitle = 'join_community'.tr(languageCode);
    } else {
      headerTitle = 'welcome_back'.tr(languageCode);
      headerSubtitle = 'login_subtitle'.tr(languageCode);
    }

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Row: Language toggle + Close button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_mode == AuthDialogMode.completeRegistration)
                      TextButton.icon(
                        onPressed: isLoading
                            ? null
                            : () => _switchMode(AuthDialogMode.login),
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
                const SizedBox(height: 6),

                // Header Icon + Title + Subtitle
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
                      isMismatch
                          ? Icons.swap_horiz_rounded
                          : (isGuardedAction
                              ? Icons.lock_person_rounded
                              : Icons.eco_rounded),
                      color: isMismatch
                          ? Colors.orange.shade800
                          : AppColors.primary,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  headerTitle,
                  style: GoogleFonts.outfit(
                    fontSize: 21,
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
                const SizedBox(height: 16),

                // Mode Switcher (Login | Register) when not in completion step
                if (_mode != AuthDialogMode.completeRegistration) ...[
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTabButton(
                            label: 'login_button'.tr(languageCode),
                            isSelected: _mode == AuthDialogMode.login,
                            onTap: () => _switchMode(AuthDialogMode.login),
                          ),
                        ),
                        Expanded(
                          child: _ModeTabButton(
                            label: 'register_button'.tr(languageCode),
                            isSelected: _mode == AuthDialogMode.register,
                            onTap: () => _switchMode(AuthDialogMode.register),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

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

                // Preserved Phone Badge in Registration Completion Mode
                if (_mode == AuthDialogMode.completeRegistration) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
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
                        const Icon(
                          Icons.lock_rounded,
                          color: Color(0xFF2E7D32),
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Body fields by mode
                if (_mode == AuthDialogMode.login) ...[
                  _buildPhoneField(
                    languageCode: languageCode,
                    isLoading: isLoading,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  _buildPasswordField(
                    languageCode: languageCode,
                    isLoading: isLoading,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _handleLoginContinue(languageCode),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleLoginContinue(languageCode),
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
                            : () async {
                                final authenticated = await context
                                    .read<AuthProvider>()
                                    .authenticateWithBiometrics(languageCode);
                                if (!mounted) return;
                                if (authenticated) {
                                  context.read<AuthProvider>().setCurrentUser(
                                    MockData.currentUser,
                                  );
                                  _showSuccessSnackBar(
                                    'login_success_biometric'.tr(languageCode),
                                  );
                                  Navigator.pop(context, true);
                                }
                              },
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
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      '--- DEVELOPMENT SHORTCUTS ---',
                      style: TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _DevShortcutButton(
                        label: 'Admin',
                        color: Colors.blue.shade700,
                        onPressed: isLoading
                            ? null
                            : () => _handleDevShortcut(UserRole.admin),
                      ),
                      _DevShortcutButton(
                        label: 'Buyer',
                        color: Colors.green.shade700,
                        onPressed: isLoading
                            ? null
                            : () => _handleDevShortcut(UserRole.buyer),
                      ),
                      _DevShortcutButton(
                        label: 'Farmer',
                        color: Colors.orange.shade700,
                        onPressed: isLoading
                            ? null
                            : () => _handleDevShortcut(UserRole.farmer),
                      ),
                    ],
                  ),
                ] else ...[
                  // Role selection (both register and completeRegistration)
                  Text(
                    'select_role'.tr(languageCode),
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _RoleCard(
                          title: 'farmer'.tr(languageCode),
                          subtitle: 'farmer_desc'.tr(languageCode),
                          icon: Icons.agriculture_rounded,
                          isSelected: _selectedRole == 'FARMER',
                          onTap: isLoading
                              ? () {}
                              : () => setState(() => _selectedRole = 'FARMER'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RoleCard(
                          title: 'buyer'.tr(languageCode),
                          subtitle: 'buyer_desc'.tr(languageCode),
                          icon: Icons.storefront_rounded,
                          isSelected: _selectedRole == 'BUYER',
                          onTap: isLoading
                              ? () {}
                              : () => setState(() => _selectedRole = 'BUYER'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nameController,
                    enabled: !isLoading,
                    autofocus: _mode == AuthDialogMode.completeRegistration,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: _mode == AuthDialogMode.completeRegistration
                        ? TextInputAction.done
                        : TextInputAction.next,
                    onFieldSubmitted:
                        _mode == AuthDialogMode.completeRegistration
                            ? (_) => _handleRegisterSubmit(languageCode)
                            : null,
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
                  if (_mode == AuthDialogMode.register) ...[
                    const SizedBox(height: 12),
                    _buildPhoneField(
                      languageCode: languageCode,
                      isLoading: isLoading,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                    _buildPasswordField(
                      languageCode: languageCode,
                      isLoading: isLoading,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmPasswordController,
                      enabled: !isLoading,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) =>
                          _handleRegisterSubmit(languageCode),
                      decoration: _inputDecoration(
                        labelText: 'confirm_password'.tr(languageCode),
                        prefixIcon: Icons.lock_outline_rounded,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: Colors.grey.shade600,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'confirm_password'.tr(languageCode);
                        }
                        if (value != _passwordController.text) {
                          return 'passwords_dont_match'.tr(languageCode);
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleRegisterSubmit(languageCode),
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

  Widget _buildPhoneField({
    required String languageCode,
    required bool isLoading,
    required TextInputAction textInputAction,
  }) {
    return TextFormField(
      controller: _phoneController,
      enabled: !isLoading,
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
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
    required TextInputAction textInputAction,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextFormField(
      controller: _passwordController,
      enabled: !isLoading,
      obscureText: _obscurePassword,
      textInputAction: textInputAction,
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

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2E7D32) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2E7D32) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF2E7D32) : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: isSelected ? Colors.white : const Color(0xFF2E7D32),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.85)
                    : Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _DevShortcutButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onPressed;

  const _DevShortcutButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
