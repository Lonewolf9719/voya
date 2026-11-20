import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/bus_schedule.dart';
import '../models/operator.dart';

class OperatorService {
  final _sb = Supabase.instance.client;

  Future<BusOperator?> getMyOperator(String userId) async {
    // Get operator membership via profiles.operator_id
    final profile = await _sb
        .from('profiles')
        .select('operator_id')
        .eq('user_id', userId)
        .maybeSingle();
    final opId = profile?['operator_id'] as String?;
    if (opId == null) return null;

    final opData = await _sb
        .from('operators')
        .select()
        .eq('id', opId)
        .maybeSingle();
    if (opData == null) return null;
    return BusOperator.fromMap(opData);
  }

  /// Register a new operator and link the current user as owner.
  Future<BusOperator> registerOperator({
    required String userId,
    required String name,
    String? phone,
    String? email,
    String? contactPerson,
    String? description,
  }) async {
    // 1. Insert operator row
    final opRow = await _sb
        .from('operators')
        .insert({
          'name': name,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (email != null && email.isNotEmpty) 'email': email,
          if (contactPerson != null && contactPerson.isNotEmpty)
            'contact_person': contactPerson,
          if (description != null && description.isNotEmpty)
            'description': description,
          'is_active': true,
        })
        .select()
        .single();
    final operator = BusOperator.fromMap(opRow);

    // 2. Create operator_members entry (owner)
    await _sb.from('operator_members').insert({
      'user_id': userId,
      'operator_id': operator.id,
      'role': 'owner',
    });

    // 3. Update profile: set operator_id and role = 'operator'
    await _sb.from('profiles').update({
      'operator_id': operator.id,
      'role': 'operator',
    }).eq('user_id', userId);

    return operator;
  }

  // --- Routes (schedules) ---

  Future<List<BusSchedule>> getSchedules(String operatorId) async {
    final rows = await _sb
        .from('bus_schedules')
        .select('*, operators(name)')
        .eq('operator_id', operatorId)
        .order('departure_time') as List<dynamic>;
    return rows.map((r) => BusSchedule.fromMap(r as Map<String, dynamic>)).toList();
  }

  Future<BusSchedule> createSchedule(Map<String, dynamic> data) async {
    final row = await _sb
        .from('bus_schedules')
        .insert(data)
        .select('*, operators(name)')
        .single();
    return BusSchedule.fromMap(row);
  }

  Future<BusSchedule> updateSchedule(String id, Map<String, dynamic> data) async {
    final row = await _sb
        .from('bus_schedules')
        .update(data)
        .eq('id', id)
        .select('*, operators(name)')
        .single();
    return BusSchedule.fromMap(row);
  }

  Future<void> toggleScheduleActive(String id, bool isActive) async {
    await _sb
        .from('bus_schedules')
        .update({'is_active': isActive})
        .eq('id', id);
  }

  // --- Staff ---

  Future<List<Map<String, dynamic>>> getStaff(String operatorId) async {
    final rows = await _sb
        .from('profiles')
        .select('id, full_name, phone, role')
        .eq('operator_id', operatorId)
        .order('full_name') as List<dynamic>;
    return rows.cast<Map<String, dynamic>>();
  }

  // --- Analytics ---

  Future<Map<String, dynamic>> getOperatorStats(String operatorId) async {
    try {
      // Total bookings
      final bookingsCount = await _sb
          .from('bookings')
          .select('id, bus_price, status, passengers')
          .eq('operator_id', operatorId);

      final rows = bookingsCount as List<dynamic>;
      int total = rows.length;
      int confirmed = 0;
      int cancelled = 0;
      double revenue = 0;

      for (final r in rows) {
        final map = r as Map<String, dynamic>;
        final status = map['status'] as String? ?? '';
        final price = (map['bus_price'] as num?)?.toDouble() ?? 0;
        final paxRaw = map['passengers'];
        final paxCount = paxRaw is List ? paxRaw.length : 1;

        if (status == 'Confirmed' || status == 'Checked-in' || status == 'Completed') {
          confirmed++;
          revenue += price * paxCount;
        }
        if (status == 'Cancelled') cancelled++;
      }

      // Active routes
      final routesRes = await _sb
          .from('bus_schedules')
          .select('id')
          .eq('operator_id', operatorId)
          .eq('is_active', true);
      final activeRoutes = (routesRes as List).length;

      return {
        'totalBookings': total,
        'confirmedBookings': confirmed,
        'cancelledBookings': cancelled,
        'totalRevenue': revenue,
        'activeRoutes': activeRoutes,
      };
    } catch (e) {
      return {
        'totalBookings': 0,
        'confirmedBookings': 0,
        'cancelledBookings': 0,
        'totalRevenue': 0.0,
        'activeRoutes': 0,
      };
    }
  }
}
