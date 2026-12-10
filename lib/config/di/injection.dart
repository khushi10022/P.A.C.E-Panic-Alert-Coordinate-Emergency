import 'package:get_it/get_it.dart';
import '../firebase/firebase_config.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../services/storage_service.dart';
import '../../services/bluetooth_service.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/fcm_service.dart';
import '../../services/firebase_storage_service.dart';

/// SheShield – Dependency Injection
///
/// GetIt service locator setup for clean dependency management.
final GetIt getIt = GetIt.instance;

Future<void> setupDependencies() async {
  // ──────────────────────────────────────────────
  // Services (Singletons)
  // ──────────────────────────────────────────────
  
  // Storage Service (Hive)
  final storageService = StorageService();
  await storageService.init();
  getIt.registerSingleton<StorageService>(storageService);

  // Location Service
  getIt.registerLazySingleton<LocationService>(() => LocationService());

  // Bluetooth Service (real BLE by default; pass --dart-define=USE_BLE_SIM=true for dev simulation)
  const useBleSim = bool.fromEnvironment('USE_BLE_SIM', defaultValue: false);
  getIt.registerLazySingleton<BluetoothService>(
    () => BluetoothService(useSimulation: useBleSim),
  );

  // Notification Service
  final notificationService = NotificationService();
  await notificationService.init();
  getIt.registerSingleton<NotificationService>(notificationService);

  // Authentication Service (uses real Firebase Auth when initialized,
  // unless --dart-define=USE_MOCK_AUTH=true is passed)
  const envMockAuth = bool.fromEnvironment('USE_MOCK_AUTH', defaultValue: false);
  final authService = AuthService(
    storageService: storageService,
    useMockAuth: envMockAuth || !FirebaseConfig.isInitialized,
  );
  getIt.registerSingleton<AuthService>(authService);

  final firestoreService = FirestoreService();
  getIt.registerSingleton<FirestoreService>(firestoreService);

  final fcmService = FcmService(
    firestoreService: firestoreService,
    notificationService: notificationService,
  );
  getIt.registerSingleton<FcmService>(fcmService);

  final firebaseStorageService = FirebaseStorageService();
  getIt.registerSingleton<FirebaseStorageService>(firebaseStorageService);
}

