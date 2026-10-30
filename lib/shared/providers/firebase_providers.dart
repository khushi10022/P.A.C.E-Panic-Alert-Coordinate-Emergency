import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../config/di/injection.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/fcm_service.dart';
import '../../services/firebase_storage_service.dart';

/// SheShield – Riverpod Firebase Providers

/// Provider for AuthService instance
final authServiceProvider = Provider<AuthService>((ref) {
  return getIt<AuthService>();
});

/// Provider for FirestoreService instance
final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  return getIt<FirestoreService>();
});

/// Provider for FcmService instance
final fcmServiceProvider = Provider<FcmService>((ref) {
  return getIt<FcmService>();
});

/// Provider for FirebaseStorageService instance
final firebaseStorageServiceProvider = Provider<FirebaseStorageService>((ref) {
  return getIt<FirebaseStorageService>();
});

/// StreamProvider listening to Firebase Auth state changes
final authStateProvider = StreamProvider<User?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.authStateChanges;
});

/// Provider for currently logged in user ID (or null)
final currentUserIdProvider = Provider<String?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.value?.uid;
});

/// StreamProvider listening to current user's emergency contacts from Firestore
final emergencyContactsStreamProvider = StreamProvider.autoDispose((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return const Stream.empty();
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.streamEmergencyContacts(uid);
});
