import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/models/mock_data.dart';
import '../../../../core/models/models.dart';
import '../../../../core/utils/localization.dart';
import '../../../../core/widgets/language_toggle_button.dart';
import '../../../../main.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../domain/entities/auth_flow_result.dart';
import '../providers/auth_provider.dart';
import './register_screen.dart';

class LoginScreen extends StatefulWidget {
  final bool returnToCaller;
  final String? suggestedRole;

  const LoginScreen({
    super.key,
    this.returnToCaller = false,
    this.suggestedRole,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _bdPhoneRegex = RegExp(r'^(?:\+88)?01[3-9]\d{8}$');

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _normalizePhoneInput(String input) {
    return input.replaceAll(RegExp(r'[\s-]+'), '').trim();
  }

  Future<void> _handleContinue(String languageCode) async {
    final authProvider = context.read<AuthProvider>();
    if (_isSubmitting || authProvider.isLoading) {
      return;
    }

    authProvider.clearError();

    if (!_formKey.currentState!.validate()) {
      return;
    }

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
        final completed = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => RegisterScreen(
              returnToCaller: widget.returnToCaller,
              initialPhone: phone,
              initialPassword: password,
              initialRole: widget.suggestedRole,
              isRegistrationCompletion: true,
            ),
          ),
        );
        if (widget.returnToCaller && completed == true && mounted) {
          Navigator.pop(context, true);
        }
        return;
      }

      if (result != null &&
          (result.status == AuthFlowStatus.loginSuccess ||
              result.status == AuthFlowStatus.registrationSuccess)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'login_success'.tr(languageCode),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            duration: const Duration(seconds: 2),
          ),
        );

        // Navigate to caller if requested, otherwise to the authenticated role's home
        if (widget.returnToCaller) {
          Navigator.pop(context, true);
        } else {
          RoleWrapper.navigate(context, authProvider.userRole);
        }
        return;
      }

      final error =
          authProvider.errorMessage ??
          'Login failed. Please check your credentials.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(child: Text(error)),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final authProvider = context.watch<AuthProvider>();
    final isLoading = authProvider.isLoading || _isSubmitting;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF2E7D32).withValues(alpha: 0.08),
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Bar with optional Back button and Language Toggle
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.returnToCaller || Navigator.canPop(context))
                        IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new_rounded),
                          onPressed: () => Navigator.maybePop(context, false),
                        )
                      else
                        const SizedBox.shrink(),
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LanguageToggleButton(compact: false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Brand Icon
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2E7D32).withValues(alpha: 0.3),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.eco_rounded,
                        size: 52,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Welcome Title
                  Center(
                    child: Text(
                      'welcome_back'.tr(languageCode),
                      style: GoogleFonts.outfit(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1B5E20),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      'login_subtitle'.tr(languageCode),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Error Banner
                  if (authProvider.errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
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
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              authProvider.errorMessage!,
                              style: TextStyle(
                                color: Colors.red.shade900,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Phone Number Field
                  TextFormField(
                    controller: _phoneController,
                    enabled: !isLoading,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'phone_number'.tr(languageCode),
                      hintText: 'phone_hint'.tr(languageCode),
                      prefixIcon: const Icon(Icons.phone_outlined),
                      filled: true,
                      fillColor: Colors.grey.shade50,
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
                        borderSide: const BorderSide(
                          color: Color(0xFF2E7D32),
                          width: 2,
                        ),
                      ),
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
                  ),
                  const SizedBox(height: 16),

                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    enabled: !isLoading,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _handleContinue(languageCode),
                    decoration: InputDecoration(
                      labelText: 'password'.tr(languageCode),
                      hintText: 'password_hint'.tr(languageCode),
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.grey.shade600,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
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
                        borderSide: const BorderSide(
                          color: Color(0xFF2E7D32),
                          width: 2,
                        ),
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
                  ),
                  const SizedBox(height: 24),

                  // Continue Button
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _handleContinue(languageCode),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        disabledBackgroundColor:
                            const Color(0xFF2E7D32).withValues(alpha: 0.6),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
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
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Biometric Option
                  if (context.watch<AuthProvider>().biometricEnabled) ...[
                    Center(
                      child: Text(
                        'or'.tr(languageCode),
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final authenticated = await context
                              .read<AuthProvider>()
                              .authenticateWithBiometrics(languageCode);
                          if (!context.mounted) return;
                          if (authenticated) {
                            context.read<AuthProvider>().setCurrentUser(
                              MockData.currentUser,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'login_success_biometric'.tr(languageCode),
                                ),
                                backgroundColor: const Color(0xFF2E7D32),
                              ),
                            );
                            if (widget.returnToCaller) {
                              Navigator.pop(context, true);
                            } else if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          }
                        },
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: Text(
                          'login_biometric'.tr(languageCode),
                          style: const TextStyle(fontSize: 15),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF2E7D32),
                          side: const BorderSide(color: Color(0xFF2E7D32)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Don't have an account? Register now link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${'dont_have_account'.tr(languageCode)} ',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 14,
                        ),
                      ),
                      GestureDetector(
                        onTap: isLoading
                            ? null
                            : () async {
                                authProvider.clearError();
                                final result = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RegisterScreen(
                                      returnToCaller: widget.returnToCaller,
                                      initialRole: widget.suggestedRole,
                                    ),
                                  ),
                                );
                                if (widget.returnToCaller &&
                                    result == true &&
                                    context.mounted) {
                                  Navigator.pop(context, true);
                                }
                              },
                        child: Text(
                          'register_now'.tr(languageCode),
                          style: const TextStyle(
                            color: Color(0xFF2E7D32),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Development shortcuts banner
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
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(fontSize: 13),
                        ),
                        onPressed: () {
                          final user = MockData.currentUser.copyWith(
                            role: UserRole.admin,
                          );
                          context.read<AuthProvider>().setCurrentUser(user);
                          if (widget.returnToCaller) {
                            Navigator.pop(context, true);
                          } else {
                            RoleWrapper.navigate(context, UserRole.admin);
                          }
                        },
                        child: const Text('Admin'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(fontSize: 13),
                        ),
                        onPressed: () {
                          final user = MockData.currentUser.copyWith(
                            role: UserRole.buyer,
                          );
                          context.read<AuthProvider>().setCurrentUser(user);
                          if (widget.returnToCaller) {
                            Navigator.pop(context, true);
                          } else {
                            RoleWrapper.navigate(context, UserRole.buyer);
                          }
                        },
                        child: const Text('Buyer'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade700,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(fontSize: 13),
                        ),
                        onPressed: () {
                          final user = MockData.currentUser.copyWith(
                            role: UserRole.farmer,
                          );
                          context.read<AuthProvider>().setCurrentUser(user);
                          if (widget.returnToCaller) {
                            Navigator.pop(context, true);
                          } else {
                            RoleWrapper.navigate(context, UserRole.farmer);
                          }
                        },
                        child: const Text('Farmer'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
