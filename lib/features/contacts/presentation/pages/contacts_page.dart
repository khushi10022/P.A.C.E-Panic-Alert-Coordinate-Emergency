import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../config/router/app_router.dart';
import '../../../../config/di/injection.dart';
import '../../../../shared/models/contact_model.dart';
import '../../../../shared/providers/firebase_providers.dart';
import '../../../../services/firestore_service.dart';
import '../../../../services/auth_service.dart';
import '../../../../widgets/contact_tile.dart';

/// SheShield – Emergency Contacts Page
class ContactsPage extends ConsumerStatefulWidget {
  const ContactsPage({super.key});

  @override
  ConsumerState<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends ConsumerState<ContactsPage> {
  @override
  Widget build(BuildContext context) {
    final contactsStream = ref.watch(emergencyContactsStreamProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Header
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 16,
                20,
                0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppStrings.emergencyContacts,
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push(AppRouter.addContact),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.person_add_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ).animate().fadeIn(),
            ),
          ),

          // Contact List Stream Handling
          contactsStream.when(
            data: (snapshot) {
              final firestoreContacts = snapshot.docs.map((doc) {
                final data = doc.data();
                return ContactModel(
                  id: doc.id,
                  name: data['name'] ?? 'Contact',
                  phone: data['phone'] ?? '',
                  relationship: data['relation'] ?? 'Friend',
                  isPrimary: data['isPrimary'] ?? false,
                  createdAt: DateTime.now(),
                );
              }).toList();

              if (firestoreContacts.isEmpty) {
                return _buildEmptyStateSliver(context);
              }

              return _buildContactListSliver(firestoreContacts);
            },
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
            error: (err, stack) => _buildErrorStateSliver(),
          ),

          // Bottom padding
          const SliverToBoxAdapter(
            child: SizedBox(height: 100),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStateSliver(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.group_add_rounded,
                size: 64,
                color: AppColors.primary.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                'No Emergency Contacts',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Add trusted family or friends to be notified during an SOS alert.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => context.push(AppRouter.addContact),
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: Text(AppStrings.addContact),
              ),
            ],
          ).animate().fadeIn(),
        ),
      ),
    );
  }

  Widget _buildErrorStateSliver() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 56,
                color: AppColors.emergency.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'Unable to Load Contacts',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Please check your connection and try again.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactListSliver(List<ContactModel> contacts) {
    final uid = getIt<AuthService>().currentUser?.uid;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Text(
              '${contacts.length} contacts added (Synced with Cloud)',
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: AppColors.textTertiary,
              ),
            ).animate().fadeIn(delay: 100.ms),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final contact = contacts[index];
                return ContactTile(
                  contact: contact,
                  index: index,
                  onTap: () {
                    context.push('${AppRouter.editContact}?id=${contact.id}');
                  },
                  onCall: () async {
                    final cleanPhone = contact.phone.replaceAll(RegExp(r'[^\d+]'), '');
                    if (cleanPhone.isEmpty) return;
                    final uri = Uri.parse('tel:$cleanPhone');
                    try {
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      }
                    } catch (e) {
                      debugPrint('Could not dial $cleanPhone: $e');
                    }
                  },
                  onDelete: () async {
                    if (uid != null) {
                      await getIt<FirestoreService>().deleteEmergencyContact(
                        uid: uid,
                        contactId: contact.id,
                      );
                    }
                  },
                );
              },
              childCount: contacts.length,
            ),
          ),
        ),
      ],
    );
  }
}
