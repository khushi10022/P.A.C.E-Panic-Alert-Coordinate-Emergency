import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pace/main.dart';
import 'package:pace/core/constants/app_strings.dart';
import 'package:pace/config/di/injection.dart';
import 'package:pace/services/auth_service.dart';
import 'package:pace/services/bluetooth_service.dart';
import 'package:pace/services/fcm_service.dart';
import 'package:pace/services/firebase_storage_service.dart';
import 'package:pace/services/firestore_service.dart';
import 'package:pace/services/location_service.dart';
import 'package:pace/services/notification_service.dart';
import 'package:pace/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    final storageService = StorageService();
    getIt.registerSingleton<StorageService>(storageService);
    getIt.registerLazySingleton<LocationService>(() => LocationService());
    getIt.registerLazySingleton<BluetoothService>(() => BluetoothService());
    final notificationService = NotificationService();
    getIt.registerSingleton<NotificationService>(notificationService);
    final authService = AuthService(
      storageService: storageService,
      useMockAuth: true,
    );
    getIt.registerSingleton<AuthService>(authService);
    final firestoreService = FirestoreService();
    getIt.registerSingleton<FirestoreService>(firestoreService);
    getIt.registerSingleton<FcmService>(
      FcmService(
        firestoreService: firestoreService,
        notificationService: notificationService,
      ),
    );
    getIt.registerSingleton<FirebaseStorageService>(FirebaseStorageService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('Splash screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: PaceApp()));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text(AppStrings.appName), findsOneWidget);

    // Unmount widget tree so SplashPage cancels its 2500ms navigation timer cleanly
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
