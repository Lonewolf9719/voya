import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;
  static final _localNotif = FlutterLocalNotificationsPlugin();

  static const _channelId = 'voya_trips';
  static const _channelName = 'Trip Reminders';
  static const _channelDesc = 'Notifications for upcoming trips and updates';

  static Future<void> initialize() async {
    // Request permission
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Setup local notifications (use monochrome ic_notification for Android 12+)
    const androidInit = AndroidInitializationSettings('@drawable/ic_notification');
    const initSettings = InitializationSettings(android: androidInit);
    await _localNotif.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create notification channel on Android
    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.high,
    );
    await _localNotif
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_showLocalNotification);

    // Register token now if already signed in at app start
    await registerToken();

    // Re-register / deregister on auth state changes (covers sign-in after startup)
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedIn) {
        await registerToken();
      } else if (data.event == AuthChangeEvent.signedOut) {
        await deregisterToken();
      }
    });
  }

  static Future<void> registerToken() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    final token = await _messaging.getToken();
    if (token == null) return;

    await Supabase.instance.client.from('device_tokens').upsert({
      'user_id': uid,
      'token': token,
      'platform': 'android',
    }, onConflict: 'user_id,token');

    // Listen for token refresh
    _messaging.onTokenRefresh.listen((newToken) {
      Supabase.instance.client.from('device_tokens').upsert({
        'user_id': uid,
        'token': newToken,
        'platform': 'android',
      }, onConflict: 'user_id,token');
    });
  }

  static Future<void> deregisterToken() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    final token = await _messaging.getToken();
    if (token == null) return;
    await Supabase.instance.client
        .from('device_tokens')
        .delete()
        .eq('user_id', uid)
        .eq('token', token);
  }

  static Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotif.show(
      notification.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_notification',
        ),
      ),
    );
  }

  static void _onNotificationTap(NotificationResponse response) {
    // Navigate to bookings screen — handled via GoRouter
  }
}
