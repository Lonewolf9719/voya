import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/bus_schedule.dart';
import '../models/fare_breakdown.dart';
import '../models/operator.dart';

double? _money(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String && value.trim().isNotEmpty) return double.tryParse(value.trim());
  return null;
}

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

  Future<Map<String, dynamic>> inviteConductor(String phone) async {
    final result = await _sb.rpc('invite_conductor', params: {
      '_phone': phone,
    });
    if (result is Map<String, dynamic>) return result;
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>?> latestNotice({
    required String busId,
    required String travelDate,
  }) async {
    final row = await _sb
        .from('departure_notices')
        .select('id, kind, delay_minutes, created_at')
        .eq('bus_id', busId)
        .eq('travel_date', travelDate)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row;
  }

  /// Push only. The server writes the notice and sends FCM HTTP v1.
  Future<Map<String, dynamic>> notifyDeparture({
    required String busId,
    required String travelDate,
    required String kind,
    int? delayMinutes,
  }) async {
    final response = await _sb.functions.invoke('notify-departure', body: {
      'bus_id': busId,
      'travel_date': travelDate,
      'kind': kind,
      if (delayMinutes != null) 'delay_minutes': delayMinutes,
    });
    final data = response.data;
    if (response.status != 200 || data is! Map) {
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ?? 'Could not send the alert');
    }
    return Map<String, dynamic>.from(data);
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
        .select(
          'id, bus_price, status, passengers, fare_subtotal, booking_fee, '
          'total_amount, operator_commission, operator_payout, platform_fee',
        )
        .eq('operator_id', operatorId) as List<dynamic>;

    var total = rows.length;
    var confirmed = 0;
    var cancelled = 0;
    var fareCents = 0;
    var payoutCents = 0;
    var platformCents = 0;

    for (final r in rows) {
      final map = r as Map<String, dynamic>;
      final status = map['status'] as String? ?? '';
      if (status == 'Cancelled') cancelled++;
      if (status == 'Confirmed' ||
          status == 'Checked-in' ||
          status == 'Completed') {
        confirmed++;
        final amounts = FareBreakdown.fromSnapshot(
          busPrice: (map['bus_price'] as num?) ?? 0,
          passengerCount: map['passengers'] is List &&
                  (map['passengers'] as List).isNotEmpty
              ? (map['passengers'] as List).length
              : 1,
          fareSubtotal: _money(map['fare_subtotal']),
          bookingFee: _money(map['booking_fee']),
          totalAmount: _money(map['total_amount']),
          operatorCommission: _money(map['operator_commission']),
          operatorPayout: _money(map['operator_payout']),
          platformFee: _money(map['platform_fee']),
        );
        fareCents += (amounts.fareSubtotal * 100).round();
        payoutCents += (amounts.operatorPayout * 100).round();
        platformCents += (amounts.platformFee * 100).round();
      }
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
      'totalRevenue': fareCents / 100,
      'fareVolume': fareCents / 100,
      'operatorPayouts': payoutCents / 100,
      'platformFees': platformCents / 100,
      'activeRoutes': (routesRes as List).length,
    };
  }
}
