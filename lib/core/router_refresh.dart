import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Notifies GoRouter when the session changes and caches the caller's role.
class RouterRefresh extends ChangeNotifier {
  RouterRefresh() {
    Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      _userId = null;
      _role = null;
      notifyListeners();
    });
  }

  String? _userId;
  String? _role;
  String? get role => _role;

  Future<void> ensureRole() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      _userId = null;
      _role = null;
      return;
    }
    if (_userId == uid && _role != null) return;
    _userId = uid;
    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('role')
          .eq('user_id', uid)
          .maybeSingle();
      final roles = await Supabase.instance.client
          .from('user_roles')
          .select('role')
          .eq('user_id', uid);
      final isAdmin = (profile?['role'] == 'admin') ||
          (roles as List).any((row) => (row as Map)['role'] == 'admin');
      _role = isAdmin ? 'admin' : (profile?['role'] as String? ?? 'passenger');
    } catch (_) {
      _role ??= 'passenger';
    }
  }

  Future<void> refresh() async {
    _role = null;
    _userId = null;
    await ensureRole();
    notifyListeners();
  }
}

final routerRefresh = RouterRefresh();
