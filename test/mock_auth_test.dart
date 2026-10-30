import 'package:flutter_test/flutter_test.dart';
import 'package:pace/services/auth_service.dart';

void main() {
  group('Mock Authentication Service Tests', () {
    late AuthService authService;

    setUp(() {
      authService = AuthService(useMockAuth: true);
    });

    test('Initial state is logged out when no storage cache exists', () {
      expect(authService.isLoggedIn, isFalse);
      expect(authService.currentUser, isNull);
      expect(authService.userId, isNull);
    });

    test('Sign up creates mock user and signs in', () async {
      final cred = await authService.signUpWithEmail(
        email: 'safety@sheshield.com',
        password: 'Password123!',
        name: 'Aisha Sharma',
      );

      expect(cred.user, isNotNull);
      expect(cred.user!.email, equals('safety@sheshield.com'));
      expect(cred.user!.displayName, equals('Aisha Sharma'));
      expect(authService.isLoggedIn, isTrue);
      expect(authService.userId, isNotNull);
      expect(authService.displayName, equals('Aisha Sharma'));
    });

    test('Sign in creates mock session', () async {
      final cred = await authService.signInWithEmail(
        email: 'test@pace.safe',
        password: 'AnyPassword',
      );

      expect(cred.user, isNotNull);
      expect(cred.user!.email, equals('test@pace.safe'));
      expect(authService.isLoggedIn, isTrue);
    });

    test('Anonymous sign in creates guest user', () async {
      final cred = await authService.signInAnonymously();

      expect(cred.user, isNotNull);
      expect(cred.user!.isAnonymous, isTrue);
      expect(authService.userId, equals('mock_guest_user'));
      expect(authService.isLoggedIn, isTrue);
    });

    test('Sign out clears user state', () async {
      await authService.signInWithEmail(
        email: 'test@pace.safe',
        password: 'AnyPassword',
      );
      expect(authService.isLoggedIn, isTrue);

      await authService.signOut();
      expect(authService.isLoggedIn, isFalse);
      expect(authService.currentUser, isNull);
      expect(authService.userId, isNull);
    });

    test('Password reset simulation completes without error', () async {
      await expectLater(
        authService.sendPasswordResetEmail('reset@sheshield.com'),
        completes,
      );
    });
  });
}

