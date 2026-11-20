import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import 'cache_service.dart';
import 'notification_service.dart';

class AuthService {
  final _sb = Supabase.instance.client;

  Session? get currentSession => _sb.auth.currentSession;
  User? get currentUser => _sb.auth.currentUser;
  Stream<AuthState> get authStream => _sb.auth.onAuthStateChange;

  /// Creates the auth user only. The profile row is inserted by
  /// handle_new_user. Role is never written from the client: the live guard
  /// forces passenger on insert, and operator is applied later by
  /// register_operator.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    return _sb.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        if (phone != null) 'phone': phone,
      },
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return _sb.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() async {
    try {
      await NotificationService.deregisterToken();
    } catch (_) {}
    try {
      await CacheService.instance.clearAll();
    } catch (_) {}
    await _sb.auth.signOut();
  }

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
    final isAdmin = await _hasAdminRole(uid) || profile.role == 'admin';
    return UserProfile(
      id: profile.id,
      userId: profile.userId,
      fullName: profile.fullName,
      email: _sb.auth.currentUser?.email ?? profile.email,
      phone: profile.phone,
      role: isAdmin ? 'admin' : profile.role,
      operatorId: profile.operatorId,
      avatarUrl: profile.avatarUrl,
    );
  }

  Future<bool> _hasAdminRole(String uid) async {
    try {
      final rows = await _sb
          .from('user_roles')
          .select('role')
          .eq('user_id', uid);
      return (rows as List).any((row) => (row as Map)['role'] == 'admin');
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final data = await _sb
        .from('profiles')
        .select('id, user_id, email, full_name, role, phone, created_at')
        .order('created_at', ascending: false);
    final users = List<Map<String, dynamic>>.from(data as List);
    try {
      final roles = await _sb.from('user_roles').select('user_id, role');
      final admins = <String>{};
      for (final row in roles as List) {
        final map = row as Map;
        if (map['role'] == 'admin') admins.add(map['user_id'] as String);
      }
      for (final user in users) {
        if (admins.contains(user['user_id'])) user['role'] = 'admin';
      }
    } catch (_) {}
    return users;
  }

  Future<void> updateUserRole(String userId, String newRole) async {
    await _sb.rpc('set_user_role', params: {
      '_user_id': userId,
      '_role': newRole,
    });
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
