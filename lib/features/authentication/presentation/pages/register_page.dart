import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../config/di/injection.dart';
import '../../../../config/firebase/firebase_config.dart';
import '../../../../config/router/app_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../core/utils/validators.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/firestore_service.dart';
import '../../../../services/storage_service.dart';
import '../../../../widgets/glass_card.dart';
import '../../../../widgets/gradient_button.dart';

/// P.A.C.E. – Register Screen
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authService = getIt<AuthService>();
      final name = _nameController.text.trim();
      final email = _emailController.text.trim();
      final phone = _phoneController.text.trim();

      final credential = await authService.signUpWithEmail(
        email: email,
        password: _passwordController.text,
        name: name,
      );

      final uid = credential.user?.uid;
      if (uid != null && FirebaseConfig.isInitialized) {
        await getIt<FirestoreService>().saveUserProfile(
          uid: uid,
          name: name,
          email: email,
          phone: phone,
          extraData: {
            'safetyScore': 85,
            'createdAt': DateTime.now().toIso8601String(),
          },
        );
      }

      // Save user profile attributes in Hive storage
      final storage = getIt<StorageService>();
      await storage.setUserName(name);
      await storage.setUserEmail(email);
      if (phone.isNotEmpty) {
        await storage.setValue('userPhone', phone);
      }

      if (mounted) {
        Helpers.lightHaptic();
        context.go(AppRouter.home);
      }
    } catch (e) {
      setState(() {
        _errorMessage = _getFriendlyErrorMessage(e.toString());
      });
      Helpers.mediumHaptic();
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _getFriendlyErrorMessage(String raw) {
    if (raw.contains('email-already-in-use')) {
      return 'An account already exists with this email.';
    } else if (raw.contains('weak-password')) {
      return 'The password is too weak. Please choose a stronger password.';
    } else if (raw.contains('invalid-email')) {
      return 'Please enter a valid email address.';
    } else if (raw.contains('network-request-failed')) {
      return 'Network error. Please check your internet connection.';
    }
    return 'Registration failed. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: AppColors.textPrimary,
            ),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // Background ambient gradient glow
          Positioned(
            top: -50,
            right: -60,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primarySurface.withValues(alpha: 0.3),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Title & Subtitle
                  Text(
                    AppStrings.createAccount,
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ).animate().fadeIn(duration: 400.ms),

                  const SizedBox(height: 6),

                  Text(
                    AppStrings.registerSubtitle,
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ).animate().fadeIn(duration: 400.ms, delay: 100.ms),

                  const SizedBox(height: 24),

                  // Error message banner
                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.emergencyLight.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.emergency.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.emergency,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                color: AppColors.emergency,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn().shake(duration: 300.ms),

                  // Form Container
                  GlassCard(
                    padding: const EdgeInsets.all(24),
                    borderRadius: 24,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Full Name
                          _buildFieldLabel(AppStrings.fullName),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _nameController,
                            validator: Validators.name,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              hintText: 'Priya Sharma',
                              prefixIcon: Icon(Icons.person_outline_rounded, color: AppColors.primaryLight, size: 20),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Email
                          _buildFieldLabel(AppStrings.email),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _emailController,
                            validator: Validators.email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              hintText: 'priya@example.com',
                              prefixIcon: Icon(Icons.email_outlined, color: AppColors.primaryLight, size: 20),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Phone Number
                          _buildFieldLabel(AppStrings.phoneNumber),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            validator: Validators.phone,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            decoration: const InputDecoration(
                              hintText: '+91 98765 43210',
                              prefixIcon: Icon(Icons.phone_outlined, color: AppColors.primaryLight, size: 20),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Password
                          _buildFieldLabel(AppStrings.password),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _passwordController,
                            validator: Validators.password,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'At least 8 chars, 1 uppercase, 1 digit',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppColors.primaryLight, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  color: AppColors.textTertiary,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Confirm Password
                          _buildFieldLabel(AppStrings.confirmPassword),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _confirmPasswordController,
                            validator: (val) => Validators.confirmPassword(val, _passwordController.text),
                            obscureText: _obscureConfirmPassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _handleRegister(),
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'Re-enter your password',
                              prefixIcon: const Icon(Icons.lock_reset_rounded, color: AppColors.primaryLight, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  color: AppColors.textTertiary,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          // Sign Up Button
                          GradientButton(
                            text: AppStrings.signUp,
                            icon: Icons.check_rounded,
                            isLoading: _isLoading,
                            onPressed: _isLoading ? null : _handleRegister,
                          ),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(duration: 500.ms, delay: 200.ms).slideY(begin: 0.08, end: 0),

                  const SizedBox(height: 24),

                  // Already have account redirect
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppStrings.alreadyHaveAccount,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Text(
                          AppStrings.signIn,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryLight,
                          ),
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 400.ms, delay: 350.ms),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }
}
