import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';

class AuthService {
  final _sb = Supabase.instance.client;

  Session? get currentSession => _sb.auth.currentSession;
  User? get currentUser => _sb.auth.currentUser;
  Stream<AuthState> get authStream => _sb.auth.onAuthStateChange;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String role = 'passenger',
  }) async {
    final res = await _sb.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName, 'phone': phone},
    );
    // Persist the chosen role immediately after account creation.
    // The DB trigger creates the profile row synchronously, so this
    // update lands on the row before the user ever sees the app.
    if (res.user != null && res.user!.identities?.isNotEmpty == true) {
      await _sb
          .from('profiles')
          .update({'role': role})
          .eq('user_id', res.user!.id);
    }
    return res;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return _sb.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() => _sb.auth.signOut();

  Future<void> resetPassword(String email) =>
      _sb.auth.resetPasswordForEmail(
        email,
        redirectTo: 'io.lonewolf.voya://login-callback',
      );

  Future<UserProfile?> fetchProfile() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return null;
    final data = await _sb
        .from('profiles')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
    if (data == null) return null;
    final profile = UserProfile.fromMap(data);
    // Prefer the auth email (always fresh); fall back to profiles.email
    return UserProfile(
      id: profile.id,
      fullName: profile.fullName,
      email: _sb.auth.currentUser?.email ?? profile.email,
      phone: profile.phone,
      role: profile.role,
      operatorId: profile.operatorId,
      avatarUrl: profile.avatarUrl,
    );
  }

  /// Admin: list all user profiles — email now included (profiles.email synced via trigger).
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final data = await _sb
        .from('profiles')
        .select('id, user_id, email, full_name, role, phone')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data as List);
  }

  /// Admin: update a user's role.
  Future<void> updateUserRole(String profileId, String newRole) async {
    await _sb
        .from('profiles')
        .update({'role': newRole})
        .eq('id', profileId);
  }

  Future<UserProfile?> updateProfile({
    required String fullName,
    String? phone,
    String? avatarUrl,
  }) async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return null;
    final data = await _sb
        .from('profiles')
        .update({
          'full_name': fullName,
          if (phone != null) 'phone': phone,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
        })
        .eq('user_id', uid)
        .select()
        .single();
    return UserProfile.fromMap(data);
  }
}
