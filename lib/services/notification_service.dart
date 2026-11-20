import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;
  static final _localNotif = FlutterLocalNotificationsPlugin();
  static StreamSubscription<String>? _refreshSub;
  static StreamSubscription<AuthState>? _authSub;
  static String? _uid;
  static String? _token;
  static bool _wired = false;

  static const _channelId = 'voya_trips';
  static const _channelName = 'Trip Reminders';
  static const _channelDesc = 'Notifications for upcoming trips and updates';

  static bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static Future<void> initialize() async {
    if (!isSupported) return;

    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const androidInit =
        AndroidInitializationSettings('@drawable/ic_notification');
    const iosInit = DarwinInitializationSettings();
    await _localNotif.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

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

    if (!_wired) {
      _wired = true;
      FirebaseMessaging.onMessage.listen(_showLocalNotification);
      _refreshSub = _messaging.onTokenRefresh.listen(_saveToken);
      _authSub =
          Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
        if (data.event == AuthChangeEvent.signedIn) {
          await registerToken();
        } else if (data.event == AuthChangeEvent.signedOut) {
          await deregisterToken();
        }
      });
    }

    await registerToken();
  }

  static Future<void> registerToken() async {
    if (!isSupported) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    final token = await _messaging.getToken().timeout(
          const Duration(seconds: 8),
          onTimeout: () => null,
        );
    if (token == null) return;
    await _saveToken(token, uid: uid);
  }

  static Future<void> _saveToken(String token, {String? uid}) async {
    final userId = uid ?? _uid ?? Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    _uid = userId;
    _token = token;
    await Supabase.instance.client.from('device_tokens').upsert({
      'user_id': userId,
      'token': token,
      'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    }, onConflict: 'user_id,token');
  }

  /// Removes the current device token. Call this before auth.signOut so the
  /// row can still be deleted under the user's RLS policy.
  static Future<void> deregisterToken() async {
    if (!isSupported) return;
    final uid = _uid ?? Supabase.instance.client.auth.currentUser?.id;
    final token = _token;
    _uid = null;
    _token = null;
    if (uid == null || token == null) return;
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

  static void _onNotificationTap(NotificationResponse response) {}

  static Future<void> dispose() async {
    await _refreshSub?.cancel();
    await _authSub?.cancel();
    _refreshSub = null;
    _authSub = null;
    _wired = false;
  }
}
