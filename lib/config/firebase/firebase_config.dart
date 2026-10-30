import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

/// SheShield – Firebase Configuration
class FirebaseConfig {
  FirebaseConfig._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  /// Initialize Firebase for the current platform.
  static Future<bool> initialize() async {
    try {
      // Prevent duplicate initialization.
      if (Firebase.apps.isNotEmpty) {
        _initialized = true;
        debugPrint('🔥 Firebase already initialized');
        return true;
      }

      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      _initialized = true;
      debugPrint('🔥 Firebase initialized successfully');
      return true;
    } catch (e, stackTrace) {
      _initialized = false;

      debugPrint('❌ Firebase initialization failed: $e');
      debugPrintStack(stackTrace: stackTrace);

      return false;
    }
  }
}