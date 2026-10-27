import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';

class BookingService {
  final _sb = Supabase.instance.client;

  Future<Booking> createBooking({
    required String scheduleId,
    required DateTime travelDate,
    required List<Passenger> passengers,
    required String paymentProvider,
    required String paymentPhone,
  }) async {
    final reference = _generateReference();
    final dateStr = travelDate.toIso8601String().split('T').first;
    final passengersJson = passengers.map((p) => p.toMap()).toList();

    final result = await _sb.rpc('create_booking', params: {
      '_schedule_id': scheduleId,
      '_travel_date': dateStr,
      '_reference': reference,
      '_passengers': passengersJson,
      '_payment_provider': paymentProvider,
    });

    // Result may be the booking row directly
    final map = result is Map<String, dynamic>
        ? result
        : (result as List<dynamic>).first as Map<String, dynamic>;

    return Booking.fromMap(map);
  }

  Future<List<Booking>> getMyBookings() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return [];

    final rows = await _sb
        .from('bookings')
        .select('*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
        .eq('user_id', uid)
        .order('booked_at', ascending: false) as List<dynamic>;

    return rows.map((r) => Booking.fromMap(r as Map<String, dynamic>)).toList();
  }

  Future<Booking?> getBookingById(String id) async {
    final data = await _sb
        .from('bookings')
        .select('*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return Booking.fromMap(data);
  }

  Future<Booking?> getBookingByReference(String ref) async {
    final data = await _sb
        .from('bookings')
        .select('*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
        .eq('reference', ref)
        .maybeSingle();
    if (data == null) return null;
    return Booking.fromMap(data);
  }

  Future<Booking> cancelBooking(String bookingId) async {
    final result = await _sb.rpc('cancel_booking', params: {
      '_booking_id': bookingId,
    });
    final map = result is Map<String, dynamic>
        ? result
        : (result as List<dynamic>).first as Map<String, dynamic>;
    return Booking.fromMap(map);
  }

  // Operator: get bookings for schedules belonging to this operator
  Future<List<Booking>> getOperatorBookings({
    String? operatorId,
    String? statusFilter,
    String? scheduleId,
    DateTime? travelDate,
    int limit = 50,
    int offset = 0,
  }) async {
    var query = _sb
        .from('bookings')
        .select('*, bus_schedules(origin, destination, departure_time, arrival_time)')
        .order('booked_at', ascending: false)
        .range(offset, offset + limit - 1);

    if (operatorId != null) {
      query = query.eq('operator_id', operatorId) as dynamic;
    }
    if (statusFilter != null && statusFilter != 'All') {
      query = query.eq('status', statusFilter) as dynamic;
    }
    if (scheduleId != null) {
      query = query.eq('bus_id', scheduleId) as dynamic;
    }

    final rows = await query as List<dynamic>;
    return rows.map((r) => Booking.fromMap(r as Map<String, dynamic>)).toList();
  }

  // Check in a passenger (operator/conductor)
  Future<Booking?> checkInBooking(String bookingId) async {
    final data = await _sb
        .from('bookings')
        .update({'status': 'Checked-in'})
        .eq('id', bookingId)
        .select('*, bus_schedules(origin, destination, departure_time, arrival_time)')
        .maybeSingle();
    if (data == null) return null;
    return Booking.fromMap(data);
  }

  String _generateReference() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = DateTime.now().millisecondsSinceEpoch;
    return List.generate(7, (i) => chars[(rand >> (i * 4)) % chars.length])
        .join();
  }
}
