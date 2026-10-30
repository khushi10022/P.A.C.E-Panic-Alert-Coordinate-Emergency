import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../config/router/app_router.dart';
import '../../../../config/di/injection.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/storage_service.dart';
import '../../../../shared/providers/user_provider.dart';

/// P.A.C.E. – Profile Page 💅
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final auth = getIt<AuthService>();
    final storage = getIt<StorageService>();
    final displayName = user?.name.isNotEmpty == true 
        ? user!.name 
        : (storage.userName ?? auth.displayName);
    final displayEmail = user?.email.isNotEmpty == true 
        ? user!.email 
        : (storage.userEmail ?? auth.currentUser?.email ?? '');
    final displayPhone = user?.phone?.isNotEmpty == true 
        ? user!.phone! 
        : (storage.getValue('userPhone', defaultValue: 'Not set') ?? 'Not set');
    final displayBlood = user?.bloodGroup?.isNotEmpty == true 
        ? user!.bloodGroup! 
        : (storage.getValue('bloodGroup', defaultValue: 'B+') ?? 'B+');
    final displayMedical = user?.medicalInfo?.isNotEmpty == true 
        ? user!.medicalInfo! 
        : (storage.getValue('medicalInfo', defaultValue: 'No known allergies') ?? 'No known allergies');

    return Scaffold(
      extendBodyBehindAppBar: true,
      // Solid hero color — visible during overscroll bounce at top
      backgroundColor: const Color(0xFF7B1E3A),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Hero Header (only gradient on the page) ──
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 16,
                20,
                28,
              ),
              decoration: const BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  // Top bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppStrings.profile,
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => context.push(AppRouter.editProfile),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.edit_rounded,
                                  color: Colors.white, size: 16),
                              const SizedBox(width: 6),
                              Text('Edit',
                                  style: GoogleFonts.outfit(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Avatar
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      gradient: AppColors.roseGoldGradient,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.4),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        Helpers.getInitials(displayName),
                        style: GoogleFonts.poppins(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ).animate().scale(
                      begin: const Offset(0.8, 0.8),
                      end: const Offset(1.0, 1.0),
                      duration: 500.ms,
                      curve: Curves.easeOutBack),

                  const SizedBox(height: 14),

                  // Name
                  Text(
                    displayName,
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),

                  Text(
                    displayEmail,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Everything below hero sits on the dark background ──
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.background,
              child: Column(
                children: [
                  // Stats Row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Row(
                      children: [
                        _statCard(
                          '${user?.safetyScore ?? 85}',
                          'Safety Score',
                          Icons.verified_user_rounded,
                          Helpers.getSafetyScoreColor(user?.safetyScore ?? 85),
                        ),
                        const SizedBox(width: 12),
                        _statCard(
                          '${user?.emergencyContactsCount ?? 2}',
                          'Contacts',
                          Icons.people_rounded,
                          AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        _statCard(
                          displayBlood,
                          'Blood',
                          Icons.bloodtype_rounded,
                          AppColors.emergency,
                        ),
                      ],
                    ).animate().fadeIn(delay: 300.ms),
                  ),

                  // Info sections
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      children: [
                        _infoTile(Icons.phone_rounded, 'Phone', displayPhone),
                        _infoTile(Icons.medical_information_rounded, 'Medical Info', displayMedical),
                        _infoTile(Icons.watch_rounded, 'Connected Device',
                            user?.connectedDeviceId ?? 'None'),
                      ],
                    ).animate().fadeIn(delay: 500.ms),
                  ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(
      String value, String label, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.outfit(
                        fontSize: 12, color: AppColors.textTertiary)),
                Text(value,
                    style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
