import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'firestore_service.dart';
import 'notification_service.dart';

/// SheShield – Firebase Cloud Messaging (FCM) Service
///
/// Handles push notification tokens, emergency alert push notifications,
/// foreground message presentation, and background alert dispatching.
class FcmService {
  final FirebaseMessaging? _firebaseMessaging;
  final FirestoreService? _firestoreService;
  final NotificationService? _notificationService;

  FcmService({
    FirebaseMessaging? firebaseMessaging,
    FirestoreService? firestoreService,
    NotificationService? notificationService,
  })  : _firebaseMessaging = firebaseMessaging ??
            (Firebase.apps.isNotEmpty && !kIsWeb && defaultTargetPlatform != TargetPlatform.windows
                ? FirebaseMessaging.instance
                : null),
        _firestoreService = firestoreService,
        _notificationService = notificationService;

  /// Initialize FCM Service, request permissions, set up handlers & fetch token
  Future<void> init({String? userId}) async {
    final messaging = _firebaseMessaging;
    if (messaging == null) {
      debugPrint('ℹ️ FCM is not supported or not initialized on this platform');
      return;
    }
    try {
      // 1. Request Push Notification permissions
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: true,
        badge: true,
        carPlay: false,
        criticalAlert: true,
        provisional: false,
        sound: true,
      );

      debugPrint('🔔 FCM Permission Status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        
        // Set foreground notification options
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

        // 2. Fetch and register FCM token
        final token = await getToken();
        if (token != null && userId != null && _firestoreService != null) {
          await syncTokenToFirestore(userId, token);
        }

        // 3. Listen to token refresh
        messaging.onTokenRefresh.listen((newToken) async {
          debugPrint('🔄 FCM Token refreshed');
          if (userId != null && _firestoreService != null) {
            await syncTokenToFirestore(userId, newToken);
          }
        });

        // 4. Setup Message Handlers
        _setupMessageHandlers();
      }
    } catch (e) {
      debugPrint('⚠️ FCM Service init warning: $e');
    }
  }

  /// Fetch FCM Registration Token
  Future<String?> getToken() async {
    final messaging = _firebaseMessaging;
    if (messaging == null) return null;
    try {
      final token = await messaging.getToken();
      debugPrint('🔑 FCM Token: $token');
      return token;
    } catch (e) {
      debugPrint('⚠️ Error getting FCM token: $e');
      return null;
    }
  }

  /// Sync FCM token to Firestore user document under fcmTokens array
  Future<void> syncTokenToFirestore(String userId, String token) async {
    try {
      final firestore = _firestoreService;
      if (firestore != null) {
        await firestore.saveUserProfile(
          uid: userId,
          name: '',
          email: '',
          extraData: {
            'fcmToken': token,
            'lastTokenUpdate': DateTime.now().toIso8601String(),
          },
        );
        debugPrint('✅ FCM Token synced to Firestore for user $userId');
      }
    } catch (e) {
      debugPrint('⚠️ Error syncing FCM token to Firestore: $e');
    }
  }

  /// Register foreground and notification-opened handlers
  void _setupMessageHandlers() {
    // Foreground message handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📩 FCM Foreground Message Received: ${message.notification?.title}');
      
      final notification = message.notification;
      final notifier = _notificationService;
      if (notification != null && notifier != null) {
        final notificationId = message.messageId?.hashCode ??
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
        notifier.showNotification(
          id: notificationId,
          title: notification.title ?? '🚨 SheShield Alert',
          body: notification.body ?? 'Emergency notification received',
          payload: message.data.toString(),
        );
      }
    });

    // Message opened app handler (when user taps notification)
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('📱 FCM Message Opened App: ${message.data}');
      // Handle deep navigation or incident viewing here if needed
    });
  }
}
