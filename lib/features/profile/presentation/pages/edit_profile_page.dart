import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../config/di/injection.dart';
import '../../../../config/firebase/firebase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/firebase_storage_service.dart';
import '../../../../services/firestore_service.dart';
import '../../../../services/storage_service.dart';
import '../../../../shared/providers/user_provider.dart';
import '../../../../widgets/gradient_button.dart';

/// P.A.C.E. – Edit Profile Page
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _bloodController;
  late final TextEditingController _medicalController;

  bool _isSaving = false;
  File? _selectedImage;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    final storage = getIt<StorageService>();
    final auth = getIt<AuthService>();

    _nameController = TextEditingController(
      text: user?.name.isNotEmpty == true ? user!.name : (storage.userName ?? auth.displayName),
    );
    _phoneController = TextEditingController(
      text: user?.phone ?? storage.getValue('userPhone', defaultValue: '+91 98765 43210') ?? '',
    );
    _bloodController = TextEditingController(
      text: user?.bloodGroup ?? storage.getValue('bloodGroup', defaultValue: 'B+') ?? '',
    );
    _medicalController = TextEditingController(
      text: user?.medicalInfo ?? storage.getValue('medicalInfo', defaultValue: 'No known allergies') ?? '',
    );
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery, maxWidth: 600);
      if (picked != null) {
        setState(() {
          _selectedImage = File(picked.path);
        });
        Helpers.lightHaptic();
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final blood = _bloodController.text.trim();
      final medical = _medicalController.text.trim();

      String? uploadedPhotoUrl;
      final auth = getIt<AuthService>();
      final uid = auth.currentUser?.uid;

      // Upload profile image to Firebase Storage if selected
      if (_selectedImage != null && uid != null && FirebaseConfig.isInitialized) {
        uploadedPhotoUrl = await getIt<FirebaseStorageService>().uploadProfileImage(
          uid: uid,
          imageFile: _selectedImage!,
        );
      }

      // Update Riverpod provider
      ref.read(userProvider.notifier).updateProfile(
        name: name,
        phone: phone,
        bloodGroup: blood,
        medicalInfo: medical,
        photoUrl: uploadedPhotoUrl,
      );

      // Save to local Hive cache
      final storage = getIt<StorageService>();
      await storage.setUserName(name);
      await storage.setValue('userPhone', phone);
      await storage.setValue('bloodGroup', blood);
      await storage.setValue('medicalInfo', medical);

      // Save to Firestore
      if (uid != null && FirebaseConfig.isInitialized) {
        await getIt<FirestoreService>().saveUserProfile(
          uid: uid,
          name: name,
          email: auth.currentUser?.email ?? '',
          phone: phone,
          bloodGroup: blood,
          medicalNotes: medical,
          extraData: uploadedPhotoUrl != null ? {'photoUrl': uploadedPhotoUrl} : null,
        );
      }

      Helpers.lightHaptic();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      debugPrint('Error saving profile changes: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final initials = Helpers.getInitials(_nameController.text);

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
        title: Text(
          AppStrings.editProfile,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar with camera tap
            Center(
              child: GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        gradient: AppColors.roseGoldGradient,
                        borderRadius: BorderRadius.circular(28),
                        image: _selectedImage != null
                            ? DecorationImage(
                                image: FileImage(_selectedImage!),
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child: _selectedImage == null
                          ? Center(
                              child: Text(
                                initials,
                                style: GoogleFonts.poppins(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            _label('Full Name'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_rounded),
              ),
            ),

            const SizedBox(height: 20),

            _label('Phone Number'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.phone_rounded),
              ),
            ),

            const SizedBox(height: 20),

            _label('Blood Group'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _bloodController,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.bloodtype_rounded),
                hintText: 'e.g., A+, B-, O+',
              ),
            ),

            const SizedBox(height: 20),

            _label('Medical Information'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _medicalController,
              maxLines: 3,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.medical_information_rounded),
                hintText: 'Allergies, conditions, medications...',
              ),
            ),

            const SizedBox(height: 32),

            GradientButton(
              text: AppStrings.saveChanges,
              icon: Icons.check_rounded,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _saveChanges,
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bloodController.dispose();
    _medicalController.dispose();
    super.dispose();
  }
}
