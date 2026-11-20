import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/bus_schedule.dart';
import '../models/operator.dart';

class OperatorService {
  final _sb = Supabase.instance.client;

  Future<BusOperator?> getMyOperator(String userId) async {
    final profile = await _sb
        .from('profiles')
        .select('operator_id')
        .eq('user_id', userId)
        .maybeSingle();
    final opId = profile?['operator_id'] as String?;
    if (opId == null) return null;

    final opData =
        await _sb.from('operators').select().eq('id', opId).maybeSingle();
    if (opData == null) return null;
    return BusOperator.fromMap(opData);
  }

  /// One transaction on the server: inactive operator, owner membership,
  /// and profile.role = operator. The company stays hidden until an admin
  /// sets is_active.
  Future<BusOperator> registerOperator({
    required String name,
    String? phone,
    String? email,
    String? contactPerson,
    String? description,
  }) async {
    final result = await _sb.rpc('register_operator', params: {
      '_name': name,
      '_phone': phone,
      '_email': email,
      '_contact_person': contactPerson,
      '_description': description,
    });
    final map = result is Map<String, dynamic>
        ? result
        : Map<String, dynamic>.from(result as Map);
    return BusOperator.fromMap(map);
  }

  Future<List<BusSchedule>> getSchedules(String operatorId) async {
    final rows = await _sb
        .from('bus_schedules')
        .select('*, operators(name)')
        .eq('operator_id', operatorId)
        .order('departure_time') as List<dynamic>;
    return rows
        .map((r) => BusSchedule.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  Future<BusSchedule> createSchedule({
    required String origin,
    required String destination,
    required String departureTime,
    required String arrivalTime,
    required int price,
    required int totalSeats,
    required String busClass,
    String duration = '',
  }) async {
    final result = await _sb.rpc('create_schedule', params: {
      '_origin': origin,
      '_destination': destination,
      '_departure_time': departureTime,
      '_arrival_time': arrivalTime,
      '_price': price,
      '_total_seats': totalSeats,
      '_bus_class': busClass,
      '_duration': duration,
    });
    final map = result is Map<String, dynamic>
        ? result
        : Map<String, dynamic>.from(result as Map);
    return BusSchedule.fromMap(map);
  }

  Future<void> toggleScheduleActive(String id, bool isActive) async {
    await _sb.rpc('set_schedule_active', params: {
      '_schedule_id': id,
      '_is_active': isActive,
    });
  }

  Future<List<Map<String, dynamic>>> getStaff(String operatorId) async {
    final rows = await _sb
        .from('profiles')
        .select('id, user_id, full_name, phone, role')
        .eq('operator_id', operatorId)
        .order('full_name') as List<dynamic>;
    return rows.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> getOperatorStats(String operatorId) async {
    final rows = await _sb
        .from('bookings')
        .select('id, bus_price, status, passengers')
        .eq('operator_id', operatorId) as List<dynamic>;

    var total = rows.length;
    var confirmed = 0;
    var cancelled = 0;
    var revenue = 0.0;

    for (final r in rows) {
      final map = r as Map<String, dynamic>;
      final status = map['status'] as String? ?? '';
      final price = (map['bus_price'] as num?)?.toDouble() ?? 0;
      final paxRaw = map['passengers'];
      final paxCount = paxRaw is List && paxRaw.isNotEmpty ? paxRaw.length : 1;
      if (status == 'Confirmed' ||
          status == 'Checked-in' ||
          status == 'Completed') {
        confirmed++;
        revenue += price * paxCount;
      }
      if (status == 'Cancelled') cancelled++;
    }

    final routesRes = await _sb
        .from('bus_schedules')
        .select('id')
        .eq('operator_id', operatorId)
        .eq('is_active', true);
    return {
      'totalBookings': total,
      'confirmedBookings': confirmed,
      'cancelledBookings': cancelled,
      'totalRevenue': revenue,
      'activeRoutes': (routesRes as List).length,
    };
  }
}
