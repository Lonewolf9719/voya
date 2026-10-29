import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';
import 'cache_service.dart';

class BookingService {
  final _sb = Supabase.instance.client;
  final _cache = CacheService.instance;

  Future<Booking> createBooking({
    required String scheduleId,
    required DateTime travelDate,
    required List<Passenger> passengers,
    required String paymentProvider,
    String paymentPhone = '',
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

    // Result may be the booking row directly or wrapped in a list
    final map = result is Map<String, dynamic>
        ? result
        : (result as List<dynamic>).first as Map<String, dynamic>;

    final booking = Booking.fromMap(map);
    // Cache immediately so the ticket is viewable offline right away
    await _cache.cacheBooking(booking);
    return booking;
  }

  Future<List<Booking>> getMyBookings() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return [];

    try {
      final rows = await _sb
          .from('bookings')
          .select(
              '*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
          .eq('user_id', uid)
          .order('booked_at', ascending: false) as List<dynamic>;

      final bookings =
          rows.map((r) => Booking.fromMap(r as Map<String, dynamic>)).toList();

      // Update local cache with fresh data
      await _cache.cacheBookings(bookings);
      return bookings;
    } catch (_) {
      // Offline or error — serve from local cache
      return _cache.getCachedBookings(uid);
    }
  }

  Future<Booking?> getBookingById(String id) async {
    try {
      final data = await _sb
          .from('bookings')
          .select(
              '*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
          .eq('id', id)
          .maybeSingle();
      if (data == null) return null;
      final booking = Booking.fromMap(data);
      await _cache.cacheBooking(booking);
      return booking;
    } catch (_) {
      // Offline — serve cached ticket (critical for QR scanning)
      return _cache.getCachedBooking(id);
    }
  }

  Future<Booking?> getBookingByReference(String ref) async {
    final data = await _sb
        .from('bookings')
        .select(
            '*, bus_schedules(origin, destination, departure_time, arrival_time), operators(name)')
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
    final booking = Booking.fromMap(map);
    await _cache.cacheBooking(booking);
    return booking;
  }

  // Returns integer seat numbers already booked for a schedule
  Future<List<int>> getBookedSeats(String scheduleId) async {
    final rows = await _sb
        .from('bookings')
        .select('passengers')
        .eq('bus_id', scheduleId)
        .inFilter('status', ['Confirmed', 'Checked-in']) as List<dynamic>;

    final seats = <int>[];
    for (final row in rows) {
      final pax = (row as Map<String, dynamic>)['passengers'];
      if (pax is List) {
        for (final p in pax) {
          final seatStr =
              (p as Map<String, dynamic>)['seatNumber'] as String?;
          final seatNum = seatStr != null ? int.tryParse(seatStr) : null;
          if (seatNum != null) seats.add(seatNum);
        }
      }
    }
    return seats;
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
    // Start with select — returns PostgrestFilterBuilder
    var query = _sb.from('bookings').select(
        '*, bus_schedules(origin, destination, departure_time, arrival_time)');

    if (operatorId != null) query = query.eq('operator_id', operatorId);
    if (statusFilter != null) query = query.eq('status', statusFilter);
    if (scheduleId != null) query = query.eq('bus_id', scheduleId);

    final rows = await query
        .order('booked_at', ascending: false)
        .range(offset, offset + limit - 1) as List<dynamic>;

    return rows
        .map((r) => Booking.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  // Check in a passenger (operator/conductor)
  Future<Booking?> checkInBooking(String bookingId) async {
    final data = await _sb
        .from('bookings')
        .update({'status': 'Checked-in'})
        .eq('id', bookingId)
        .select(
            '*, bus_schedules(origin, destination, departure_time, arrival_time)')
        .maybeSingle();
    if (data == null) return null;
    return Booking.fromMap(data);
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String bookingId,
    required double amount,
    required String paymentProvider,
    required String paymentPhone,
  }) async {
    final network = _toElicateNetwork(paymentProvider);
    final response = await _sb.functions.invoke(
      'initiate-payment',
      body: {
        'booking_id': bookingId,
        'amount': amount,
        'phone': paymentPhone,
        'network': network,
      },
    );
    if (response.data == null) {
      throw Exception('Payment initiation failed (status ${response.status})');
    }
    return response.data as Map<String, dynamic>;
  }

  String _toElicateNetwork(String provider) {
    switch (provider) {
      case 'mtn_momo':
        return 'MTN';
      case 'airtel_money':
        return 'AIRTEL';
      case 'zamtel_kwacha':
        return 'ZAMTEL';
      default:
        return 'MTN';
    }
  }

  String _generateReference() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rand = DateTime.now().millisecondsSinceEpoch;
    return List.generate(7, (i) => chars[(rand >> (i * 4)) % chars.length])
        .join();
  }
}
