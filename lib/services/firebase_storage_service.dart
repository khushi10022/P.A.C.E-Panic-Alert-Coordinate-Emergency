import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// SheShield – Firebase Storage Service
///
/// Handles cloud storage uploads for user avatars and emergency audio/photo evidence.
class FirebaseStorageService {
  final FirebaseStorage? _storage;

  FirebaseStorageService({FirebaseStorage? storage})
      : _storage = storage ?? (Firebase.apps.isNotEmpty ? FirebaseStorage.instance : null);

  /// Upload User Profile Picture
  Future<String?> uploadProfileImage({
    required String uid,
    required File imageFile,
  }) async {
    final storage = _storage;
    if (storage == null) {
      debugPrint('⚠️ Firebase Storage is not available');
      return null;
    }
    try {
      final ref = storage.ref().child('users/$uid/profile.jpg');
      final uploadTask = await ref.putFile(imageFile);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      debugPrint('🖼️ Profile image uploaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('⚠️ Error uploading profile image: $e');
      return null;
    }
  }

  /// Upload Emergency Audio Evidence File captured during SOS
  Future<String?> uploadEmergencyAudio({
    required String incidentId,
    required File audioFile,
  }) async {
    final storage = _storage;
    if (storage == null) {
      debugPrint('⚠️ Firebase Storage is not available');
      return null;
    }
    try {
      final fileName = 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final ref = storage.ref().child('incidents/$incidentId/audio/$fileName');
      final uploadTask = await ref.putFile(
        audioFile,
        SettableMetadata(contentType: 'audio/m4a'),
      );
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      debugPrint('🎙️ Emergency audio evidence uploaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('⚠️ Error uploading emergency audio: $e');
      return null;
    }
  }

  /// Upload Emergency Camera Photo Evidence File
  Future<String?> uploadEmergencyPhoto({
    required String incidentId,
    required File photoFile,
  }) async {
    final storage = _storage;
    if (storage == null) {
      debugPrint('⚠️ Firebase Storage is not available');
      return null;
    }
    try {
      final fileName = 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = storage.ref().child('incidents/$incidentId/evidence/$fileName');
      final uploadTask = await ref.putFile(
        photoFile,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      debugPrint('📸 Emergency photo evidence uploaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      debugPrint('⚠️ Error uploading emergency photo: $e');
      return null;
    }
  }
}
