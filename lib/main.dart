import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_strings.dart';
import 'config/router/app_router.dart';
import 'config/di/injection.dart';
import 'config/firebase/firebase_config.dart';
import 'services/auth_service.dart';
import 'services/fcm_service.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize Firebase first
  await FirebaseConfig.initialize();

  // Initialize dependencies after Firebase
  await setupDependencies();

  // Initialize FCM push notifications non-blockingly when Firebase is available
  if (FirebaseConfig.isInitialized) {
    final storage = getIt<StorageService>();
    final auth = getIt<AuthService>();
    final uid = auth.userId ?? storage.userId;
    unawaited(getIt<FcmService>().init(userId: uid));
  }

  runApp(
    const ProviderScope(
      child: PaceApp(),
    ),
  );
}

class PaceApp extends StatelessWidget {
  const PaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: AppRouter.router,
    );
  }
}