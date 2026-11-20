import 'package:supabase_flutter/supabase_flutter.dart';

class AdminService {
  final _sb = Supabase.instance.client;

  /// Returns platform-wide stats (admin only — guarded server-side by RLS).
  Future<Map<String, dynamic>> getPlatformStats() async {
    final data = await _sb.rpc('get_admin_stats');
    return Map<String, dynamic>.from(data as Map);
  }

  /// All operators with their schedule and member counts.
  Future<List<Map<String, dynamic>>> getAllOperators() async {
    final data = await _sb
        .from('operators')
        .select(
          'id, name, phone, email, contact_person, is_active, created_at, '
          'bus_schedules(count), operator_members(count)',
        )
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data as List);
  }

  /// Toggle whether an operator is active / suspended.
  Future<void> setOperatorActive(String operatorId,
      {required bool active}) async {
    await _sb
        .from('operators')
        .update({'is_active': active}).eq('id', operatorId);
  }

  /// All bookings platform-wide — optionally filtered by status.
  Future<List<Map<String, dynamic>>> getAllBookings({
    String? statusFilter,
    int limit = 150,
  }) async {
    var query = _sb.from('bookings').select(
          '*, bus_schedules(origin, destination, departure_time)',
        );
    if (statusFilter != null && statusFilter.isNotEmpty) {
      query = query.eq('status', statusFilter);
    }
    final data =
        await query.order('booked_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(data as List);
  }

  /// Cancel any booking (admin override).
  Future<void> cancelBookingAdmin(String bookingId) async {
    await _sb
        .from('bookings')
        .update({'status': 'cancelled'}).eq('id', bookingId);
  }
}
