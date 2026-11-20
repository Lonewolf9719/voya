import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Emits the current Supabase session (null = signed out).
final sessionProvider = StreamProvider<Session?>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange
      .map((event) => event.session);
});

/// Loaded profile for the current user.
final profileProvider = FutureProvider<UserProfile?>((ref) async {
  final session = ref.watch(sessionProvider).valueOrNull;
  if (session == null) return null;
  return ref.read(authServiceProvider).fetchProfile();
});

/// Re-fetchable profile (use this with ref.refresh after update).
/// Watches sessionProvider so it automatically rebuilds on sign-in / sign-out,
/// ensuring no stale profile is shown after an account switch.
final profileNotifierProvider =
    AsyncNotifierProvider<ProfileNotifier, UserProfile?>(ProfileNotifier.new);

class ProfileNotifier extends AsyncNotifier<UserProfile?> {
  @override
  Future<UserProfile?> build() async {
    // ref.watch(sessionProvider) registers a dependency on the *stream* itself,
    // so this notifier rebuilds on every auth event (sign-in, sign-out, token
    // refresh), not just the first emission.
    // Using .future would only react to the first emission — wrong for account
    // switching.
    final session = ref.watch(sessionProvider).valueOrNull;
    if (session == null) return null;
    return ref.read(authServiceProvider).fetchProfile();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
        () => ref.read(authServiceProvider).fetchProfile());
  }

  Future<void> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      return ref.read(authServiceProvider).updateProfile(
            fullName: fullName,
            phone: phone,
          );
    });
  }
}
