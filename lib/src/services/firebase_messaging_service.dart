
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../firebase_options.dart';
import 'notify.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  debugPrint('Background notification: ${message.messageId}');
}

class FirebaseMessagingService {
  FirebaseMessagingService._();

  static final FirebaseMessagingService instance =
      FirebaseMessagingService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const AndroidNotificationChannel _channel =
      AndroidNotificationChannel(
    'wayv_notifications',
    'WAYV Notifications',
    description: 'Notifications from WAYV',
    importance: Importance.high,
  );

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      initializationSettings,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    FirebaseMessaging.onMessage.listen(_showNotification);

    FirebaseMessaging.onMessageOpenedApp.listen(
      _handleNotificationTap,
    );

    final initialMessage =
        await _messaging.getInitialMessage();

    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }

    // Save a token whenever a user signs in.
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _saveDeviceToken(user.uid);
      }
    });

    // Save a refreshed token.
    _messaging.onTokenRefresh.listen((newToken) async {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        await _saveDeviceToken(user.uid, token: newToken);
      }
    });

    // Also check the current signed-in user.
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser != null) {
      await _saveDeviceToken(currentUser.uid);
    }
  }

  Future<void> _saveDeviceToken(
    String userId, {
    String? token,
  }) async {
    try {
      final deviceToken = token ?? await _messaging.getToken();

      if (deviceToken == null || deviceToken.isEmpty) {
        debugPrint('WAYV: No FCM token available yet.');
        return;
      }

      final platform = defaultTargetPlatform == TargetPlatform.iOS
          ? 'ios'
          : 'android';

      await Supabase.instance.client
          .from('device_tokens')
          .upsert(
        {
          'user_id': userId,
          'fcm_token': deviceToken,
          'platform': platform,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'fcm_token',
      );

      debugPrint('WAYV: Device token saved successfully.');
    } catch (error) {
      debugPrint('WAYV: Could not save device token: $error');
    }
  }

  Future<void> _showNotification(RemoteMessage message) async {
    final notification = message.notification;

    if (notification == null) return;

    // No alert for the chat I am already reading
    final chatId = message.data['chatId'];
    if (chatId != null && chatId == openChatId) return;

    await _localNotifications.show(
      notification.hashCode,
      notification.title ?? 'WAYV',
      notification.body ?? '',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
    );
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('WAYV notification tapped: ${message.data}');
    // We'll connect notification navigation later.
  }
}
