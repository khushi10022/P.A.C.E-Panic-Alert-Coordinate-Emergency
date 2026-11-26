import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/di/injection.dart';
import '../../config/firebase/firebase_config.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../models/user_model.dart';

/// SheShield – User Provider
///
/// Manages the current user state across the app.
final userProvider = StateNotifierProvider<UserNotifier, UserModel?>((ref) {
  return UserNotifier();
});

class UserNotifier extends StateNotifier<UserModel?> {
  UserNotifier() : super(null);

  /// Load user profile from Firestore and sync to local Hive cache
  Future<void> loadFromFirestore(String uid) async {
    if (!FirebaseConfig.isInitialized || uid.isEmpty) return;
    try {
      final doc = await getIt<FirestoreService>().getUserProfile(uid);
      final data = doc?.data();
      if (data != null) {
        final user = UserModel.fromMap({...data, 'id': doc!.id});
        state = user;

        final storage = getIt<StorageService>();
        if (user.name.isNotEmpty) await storage.setUserName(user.name);
        if (user.email.isNotEmpty) await storage.setUserEmail(user.email);
        if (user.phone != null && user.phone!.isNotEmpty) {
          await storage.setValue('userPhone', user.phone);
        }
        if (user.bloodGroup != null && user.bloodGroup!.isNotEmpty) {
          await storage.setValue('bloodGroup', user.bloodGroup);
        }
        if (user.medicalInfo != null && user.medicalInfo!.isNotEmpty) {
          await storage.setValue('medicalInfo', user.medicalInfo);
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error hydrating user from Firestore: $e');
    }
  }

  /// Load mock user for development
  void loadMockUser() {
    state = UserModel.mock();
  }

  /// Update user
  void updateUser(UserModel user) {
    state = user;
  }

  /// Update specific fields
  void updateProfile({
    String? name,
    String? phone,
    String? bloodGroup,
    String? medicalInfo,
    String? photoUrl,
  }) {
    if (state == null) return;
    state = state!.copyWith(
      name: name,
      phone: phone,
      bloodGroup: bloodGroup,
      medicalInfo: medicalInfo,
      photoUrl: photoUrl,
      updatedAt: DateTime.now(),
    );
  }

  /// Update safety score
  void updateSafetyScore(int score) {
    if (state == null) return;
    state = state!.copyWith(safetyScore: score);
  }

  /// Clear user data (logout)
  void clear() {
    state = null;
  }
}
