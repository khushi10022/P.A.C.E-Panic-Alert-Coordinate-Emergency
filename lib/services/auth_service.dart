import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'storage_service.dart';

/// SheShield – Mock Firebase User for Offline/Mock Testing
class MockUser implements User {
  @override
  final String uid;

  @override
  final String? email;

  String? _displayName;

  @override
  String? get displayName => _displayName;

  @override
  final String? phoneNumber;

  @override
  final String? photoURL;

  @override
  final bool isAnonymous;

  @override
  final bool emailVerified;

  MockUser({
    required this.uid,
    this.email,
    String? displayName,
    this.phoneNumber,
    this.photoURL,
    this.isAnonymous = false,
    this.emailVerified = true,
  }) : _displayName = displayName;

  @override
  Future<void> updateDisplayName(String? name) async {
    _displayName = name;
  }

  @override
  Future<void> updateEmail(String newEmail) async {}

  @override
  Future<void> updatePassword(String newPassword) async {}

  @override
  Future<void> updatePhotoURL(String? photoUri) async {}

  @override
  Future<void> delete() async {}

  @override
  Future<void> reload() async {}

  @override
  Future<String> getIdToken([bool forceRefresh = false]) async =>
      'mock_jwt_token_${DateTime.now().millisecondsSinceEpoch}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// SheShield – Mock User Credential
class MockUserCredential implements UserCredential {
  @override
  final User? user;

  @override
  final AuthCredential? credential;

  @override
  final AdditionalUserInfo? additionalUserInfo;

  MockUserCredential({
    this.user,
    this.credential,
    this.additionalUserInfo,
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// SheShield – Authentication Service
///
/// Supports both Mock Authentication (for quick development, testing, offline mode)
/// and real Firebase Authentication.
class AuthService {
  final FirebaseAuth? _firebaseAuth;
  final StorageService? _storageService;
  final bool useMockAuth;

  User? _mockCurrentUser;
  final StreamController<User?> _authStateController =
      StreamController<User?>.broadcast();

  AuthService({
    FirebaseAuth? firebaseAuth,
    StorageService? storageService,
    this.useMockAuth = true,
  })  : _firebaseAuth = firebaseAuth ??
            (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
        _storageService = storageService {
    if (useMockAuth) {
      final storage = _storageService;
      if (storage != null && storage.isLoggedIn) {
        final uid = storage.userId ?? 'mock_user_sheshield_001';
        final email = storage.userEmail ?? 'user@sheshield.com';
        final name = storage.userName ?? 'Safety User';
        _mockCurrentUser = MockUser(
          uid: uid,
          email: email,
          displayName: name,
        );
      }
    }
  }

  /// Stream of authentication state changes.
  /// Yields current user immediately upon subscription, followed by all future changes.
  Stream<User?> get authStateChanges async* {
    if (useMockAuth) {
      yield _mockCurrentUser;
      yield* _authStateController.stream;
    } else {
      if (_firebaseAuth != null) {
        yield* _firebaseAuth.authStateChanges();
      } else {
        yield null;
      }
    }
  }

  /// Currently logged in User
  User? get currentUser => useMockAuth ? _mockCurrentUser : _firebaseAuth?.currentUser;

  /// Check if user is logged in
  bool get isLoggedIn => currentUser != null;

  /// Current User Unique Identifier
  String? get userId => currentUser?.uid;

  /// User Display Name or email fallback
  String get displayName {
    final user = currentUser;
    if (user != null) {
      if (user.displayName != null && user.displayName!.isNotEmpty) {
        return user.displayName!;
      }
      if (user.email != null) {
        return user.email!.split('@').first;
      }
    }
    return _storageService?.userName ?? 'Safety User';
  }

  /// Sign Up with Email and Password
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
    String? name,
  }) async {
    if (useMockAuth) {
      // Realistic simulation delay
      await Future.delayed(const Duration(milliseconds: 500));

      final effectiveName = (name != null && name.isNotEmpty)
          ? name
          : email.trim().split('@').first;
      final uid = 'mock_user_${DateTime.now().millisecondsSinceEpoch}';

      final mockUser = MockUser(
        uid: uid,
        email: email.trim(),
        displayName: effectiveName,
      );

      _mockCurrentUser = mockUser;
      _authStateController.add(mockUser);

      await _syncLocalSession(mockUser);
      debugPrint('🎭 [MockAuth] User registered: ${mockUser.email} (UID: $uid)');
      return MockUserCredential(user: mockUser);
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      throw StateError('Firebase Authentication is not initialized or connected.');
    }
    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      if (name != null && name.isNotEmpty) {
        await credential.user?.updateDisplayName(name);
      }

      await _syncLocalSession(credential.user);
      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint('⚠️ Auth error during signUp: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('⚠️ Auth unexpected error during signUp: $e');
      rethrow;
    }
  }

  /// Sign In with Email and Password
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (useMockAuth) {
      // Realistic simulation delay
      await Future.delayed(const Duration(milliseconds: 500));

      final trimmedEmail = email.trim();
      final storage = _storageService;
      final existingName = storage?.userName ??
          (trimmedEmail.contains('@') ? trimmedEmail.split('@').first : 'Safety User');
      final existingUid = storage?.userId ?? 'mock_user_${trimmedEmail.hashCode.abs()}';

      final mockUser = MockUser(
        uid: existingUid,
        email: trimmedEmail,
        displayName: existingName.isNotEmpty ? existingName : 'Safety User',
      );

      _mockCurrentUser = mockUser;
      _authStateController.add(mockUser);

      await _syncLocalSession(mockUser);
      debugPrint('🎭 [MockAuth] User signed in: ${mockUser.email} (UID: $existingUid)');
      return MockUserCredential(user: mockUser);
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      throw StateError('Firebase Authentication is not initialized or connected.');
    }
    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      await _syncLocalSession(credential.user);
      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint('⚠️ Auth error during signIn: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('⚠️ Auth unexpected error during signIn: $e');
      rethrow;
    }
  }

  /// Anonymous Emergency Sign In (Guest SOS Mode)
  Future<UserCredential> signInAnonymously() async {
    if (useMockAuth) {
      await Future.delayed(const Duration(milliseconds: 350));

      const guestUid = 'mock_guest_user';
      final mockUser = MockUser(
        uid: guestUid,
        email: 'guest@sheshield.safe',
        displayName: 'Guest SOS User',
        isAnonymous: true,
      );

      _mockCurrentUser = mockUser;
      _authStateController.add(mockUser);

      await _syncLocalSession(mockUser);
      debugPrint('🎭 [MockAuth] Guest signed in (UID: $guestUid)');
      return MockUserCredential(user: mockUser);
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      throw StateError('Firebase Authentication is not initialized or connected.');
    }
    try {
      final credential = await auth.signInAnonymously();
      await _syncLocalSession(credential.user);
      return credential;
    } catch (e) {
      debugPrint('⚠️ Auth error during anonymous signIn: $e');
      rethrow;
    }
  }

  /// Send Password Reset Email
  Future<void> sendPasswordResetEmail(String email) async {
    if (useMockAuth) {
      await Future.delayed(const Duration(milliseconds: 400));
      debugPrint('🎭 [MockAuth] Password reset simulation for: $email');
      return;
    }

    final auth = _firebaseAuth;
    if (auth == null) {
      throw StateError('Firebase Authentication is not initialized or connected.');
    }
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      debugPrint('⚠️ Auth error during password reset: ${e.code} - ${e.message}');
      rethrow;
    }
  }

  /// Sign Out User and clear local storage session
  Future<void> signOut() async {
    if (useMockAuth) {
      _mockCurrentUser = null;
      _authStateController.add(null);
      final storage = _storageService;
      if (storage != null) {
        await storage.clearUserData();
      }
      debugPrint('🎭 [MockAuth] User signed out');
      return;
    }

    try {
      if (_firebaseAuth != null) {
        await _firebaseAuth.signOut();
      }
      final storage = _storageService;
      if (storage != null) {
        await storage.clearUserData();
      }
      debugPrint('🔓 User signed out successfully');
    } catch (e) {
      debugPrint('⚠️ Auth error during signOut: $e');
      rethrow;
    }
  }

  /// Delete current user account and wipe session
  Future<void> deleteAccount() async {
    if (useMockAuth) {
      _mockCurrentUser = null;
      _authStateController.add(null);
      final storage = _storageService;
      if (storage != null) {
        await storage.clearUserData();
      }
      debugPrint('🎭 [MockAuth] Account deleted');
      return;
    }

    try {
      final user = currentUser;
      if (user != null) {
        await user.delete();
      }
      final storage = _storageService;
      if (storage != null) {
        await storage.clearUserData();
      }
      debugPrint('🗑️ User account deleted successfully');
    } on FirebaseAuthException catch (e) {
      debugPrint('⚠️ Auth error during deleteAccount: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('⚠️ Unexpected error during deleteAccount: $e');
      rethrow;
    }
  }

  /// Helper to sync authenticated user data to local Hive storage
  Future<void> _syncLocalSession(User? user) async {
    final storage = _storageService;
    if (user != null && storage != null) {
      await storage.setLoggedIn(true);
      await storage.setUserId(user.uid);
      final email = user.email;
      if (email != null) {
        await storage.setUserEmail(email);
      }
      final name = user.displayName;
      if (name != null) {
        await storage.setUserName(name);
      }
    }
  }

  /// Clean up stream controller
  void dispose() {
    _authStateController.close();
  }
}
