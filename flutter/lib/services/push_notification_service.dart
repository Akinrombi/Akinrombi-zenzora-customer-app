import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'supabase_service.dart';

@pragma('vm:entry-point')
Future<void> zenzoraFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (error, stackTrace) {
    debugPrint('Firebase background initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

class PushNotificationService {
  PushNotificationService._();
  static final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'com.zenzora.customer.orders',
    'Zenzora order updates',
    description: 'Updates about your Zenzora orders and deliveries.',
    importance: Importance.max,
  );
  static bool _initialized = false;
  static String? _lastUserId;

  static Future<void> initialize({required void Function(String orderId) onOrderTap}) async {
    if (_initialized || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(zenzoraFirebaseBackgroundHandler);
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    const initialization = InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'));
    await _local.initialize(initialization, onDidReceiveNotificationResponse: (response) {
      final orderId = response.payload;
      if (orderId == null || orderId.isEmpty) return;
      try { onOrderTap(orderId); } catch (error, stackTrace) {
        debugPrint('Notification tap navigation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
    await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(_channel);
    FirebaseMessaging.onMessage.listen((message) { unawaited(_showForegroundNotification(message)); });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final orderId = message.data['order_id']?.toString();
      if (orderId == null || orderId.isEmpty) return;
      try { onOrderTap(orderId); } catch (error, stackTrace) {
        debugPrint('Opened-notification navigation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
    final initialMessage = await messaging.getInitialMessage();
    final initialOrderId = initialMessage?.data['order_id']?.toString();
    if (initialOrderId != null && initialOrderId.isNotEmpty) {
      WidgetsBindingPostFrame.run(() => onOrderTap(initialOrderId));
    }
    messaging.onTokenRefresh.listen(
      (token) => unawaited(_registerToken(refreshedToken: token)),
      onError: (Object error) => debugPrint('FCM token refresh stream failed: $error'),
    );
    SupabaseService.authChanges?.listen(
      (state) {
        if (state.session?.user.id != null) {
          unawaited(_registerToken());
        } else {
          _lastUserId = null;
        }
      },
      onError: (Object error) => debugPrint('Supabase auth listener for FCM failed: $error'),
    );
    _initialized = true;
    await _registerToken();
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    try {
      final notification = message.notification;
      final title = notification?.title ?? message.data['title']?.toString();
      final body = notification?.body ?? message.data['body']?.toString();
      if (title == null || title.isEmpty || body == null || body.isEmpty) return;
      await _local.show(
        message.hashCode, title, body,
        NotificationDetails(android: AndroidNotificationDetails(
          _channel.id, _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max, priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        )),
        payload: message.data['order_id']?.toString(),
      );
    } catch (error, stackTrace) {
      debugPrint('Foreground notification display failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> _registerToken({String? refreshedToken}) async {
    try {
      final client = SupabaseService.client;
      if (client == null) return;
      final user = client.auth.currentUser;
      if (user == null) return;
      final token = refreshedToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      if (_lastUserId != null && _lastUserId != user.id) {
        await client.from('customer_fcm_tokens').delete().eq('user_id', _lastUserId!).eq('token', token);
      }
      await client.from('customer_fcm_tokens').upsert({
        'user_id': user.id, 'token': token, 'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,token');
      _lastUserId = user.id;
    } catch (error, stackTrace) {
      debugPrint('Customer FCM token registration failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static Future<void> unregisterCurrentDevice() async {
    try {
      final client = SupabaseService.client;
      final user = client?.auth.currentUser;
      if (client == null || user == null) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await client
          .from('customer_fcm_tokens')
          .delete()
          .eq('user_id', user.id)
          .eq('token', token);
    } catch (error, stackTrace) {
      debugPrint('Customer push-token cleanup failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _lastUserId = null;
    }
  }


}

class WidgetsBindingPostFrame {
  static void run(void Function() callback) {
    Future<void>.delayed(const Duration(milliseconds: 350), callback);
  }
}