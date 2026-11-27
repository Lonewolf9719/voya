import 'package:supabase_flutter/supabase_flutter.dart';

class AdminService {
  final _sb = Supabase.instance.client;

  Future<Map<String, dynamic>> getPlatformStats() async {
    final data = await _sb.rpc('get_admin_stats');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> getAllOperators() async {
    final data = await _sb
        .from('operators')
        .select(
          'id, name, phone, email, contact_person, description, is_active, created_at, '
          'bus_schedules(count), operator_members(count)',
        )
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data as List);
  }

  Future<void> setOperatorActive(String operatorId,
      {required bool active}) async {
    await _sb.rpc('set_operator_active', params: {
      '_operator_id': operatorId,
      '_active': active,
    });
  }

  Future<List<Map<String, dynamic>>> getAllBookings({
    String? statusFilter,
    int limit = 150,
  }) async {
    var query = _sb.from('bookings').select(
          'id, reference, user_id, status, bus_price, fare_subtotal, booking_fee, '
          'total_amount, operator_commission, operator_payout, platform_fee, '
          'booked_at, travel_date, bus_origin, bus_destination, bus_departure_time, passengers',
        );
    if (statusFilter != null && statusFilter.isNotEmpty) {
      query = query.eq('status', statusFilter);
    }
    final data =
        await query.order('booked_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(data as List);
  }

  Future<void> cancelBookingAdmin(String bookingId) async {
    await _sb.rpc('admin_cancel_booking', params: {
      '_booking_id': bookingId,
    });
  }
}
