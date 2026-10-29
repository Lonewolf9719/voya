import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'services/cache_service.dart';
import 'services/notification_service.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  await NotificationService.initialize();

  // Warm up the local SQLite cache (opens/creates the DB file on first run).
  await CacheService.instance.database;

  runApp(const ProviderScope(child: VoyaApp()));
}

class VoyaApp extends ConsumerStatefulWidget {
  const VoyaApp({super.key});
  @override
  ConsumerState<VoyaApp> createState() => _VoyaAppState();
}

class _VoyaAppState extends ConsumerState<VoyaApp> {
  late final GoRouter _router;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    // Create the router once and keep it — re-creating it on every build
    // would reset all navigation state.
    _router = buildRouter();

    // Listen for the passwordRecovery event fired when a user taps the reset
    // link in their email. Supabase processes the deep-link token and raises
    // this event; we then push the ResetPasswordScreen.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _router.push('/reset-password');
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Voya',
      theme: VoyaTheme.light,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}
