import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@pragma('vm:entry-point')
Future<void> zenzoraFirebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotificationService {
  PushNotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'com.zenzora.customer.orders',
    'Zenzora order updates',
    description: 'Updates about your Zenzora orders and deliveries.',
    importance: Importance.max,
  );
  static bool _initialized = false;
  static String? _lastUserId;

  static Future<void> initialize({
    required void Function(String orderId) onOrderTap,
  }) async {
    if (_initialized || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(zenzoraFirebaseBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    const initialization = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _local.initialize(
      initialization,
      onDidReceiveNotificationResponse: (response) {
        final orderId = response.payload;
        if (orderId != null && orderId.isNotEmpty) onOrderTap(orderId);
      },
    );
    await _local
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      final title = notification?.title ?? message.data['title']?.toString();
      final body = notification?.body ?? message.data['body']?.toString();
      if (title == null || body == null) return;
      final orderId = message.data['order_id']?.toString();
      await _local.show(
        message.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        payload: orderId,
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final orderId = message.data['order_id']?.toString();
      if (orderId != null && orderId.isNotEmpty) onOrderTap(orderId);
    });
    final initialMessage = await messaging.getInitialMessage();
    final initialOrderId = initialMessage?.data['order_id']?.toString();
    if (initialOrderId != null && initialOrderId.isNotEmpty) {
      WidgetsBindingPostFrame.run(() => onOrderTap(initialOrderId));
    }

    await _registerToken();
    messaging.onTokenRefresh.listen((_) => _registerToken());
    Supabase.instance.client.auth.onAuthStateChange.listen((state) async {
      final userId = state.session?.user.id;
      if (userId != null) {
        await _registerToken();
      } else {
        _lastUserId = null;
      }
    });
    _initialized = true;
  }

  static Future<void> _registerToken() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) return;

    if (_lastUserId != null && _lastUserId != user.id) {
      await client
          .from('customer_fcm_tokens')
          .delete()
          .eq('user_id', _lastUserId!)
          .eq('token', token);
    }
    await client.from('customer_fcm_tokens').upsert({
      'user_id': user.id,
      'token': token,
      'platform': 'android',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,token');
    _lastUserId = user.id;
  }
}

class WidgetsBindingPostFrame {
  static void run(void Function() callback) {
    // Defer navigation until the first frame has been mounted.
    Future<void>.delayed(const Duration(milliseconds: 350), callback);
  }
}
