import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/boarding.dart';
import '../models/booking.dart';
import '../models/fare_breakdown.dart';
import 'cache_service.dart';

class BookingService {
  final _sb = Supabase.instance.client;
  final _cache = CacheService.instance;

  static const _columns =
      'id, user_id, bus_id, operator_id, reference, passengers, seat_number, '
      'bus_price, fare_subtotal, booking_fee, total_amount, operator_commission, '
      'operator_payout, platform_fee, payment_provider, payment_phone, payment_transaction_id, '
      'status, booked_at, travel_date, departure_id, bus_operator, bus_origin, '
      'bus_destination, bus_departure_time, bus_arrival_time, bus_duration, '
      'ticket_rev, ticket_payload, ticket_sig, ticket_key_id';

  Future<Booking> createBooking({
    required String scheduleId,
    required DateTime travelDate,
    required List<Passenger> passengers,
    required String paymentProvider,
    String paymentPhone = '',
  }) async {
    final dateStr = travelDate.toIso8601String().split('T').first;
    final result = await _sb.rpc('create_booking', params: {
      '_schedule_id': scheduleId,
      '_travel_date': dateStr,
      '_passengers': passengers.map((p) => p.toMap()).toList(),
      '_payment_provider': paymentProvider,
      '_payment_phone': paymentPhone,
    });

    final map = result is Map<String, dynamic>
        ? result
        : Map<String, dynamic>.from((result as List).first as Map);
    final booking = await _ensureTicket(Booking.fromMap(map));
    await _cache.cacheBooking(booking);
    return booking;
  }

  Future<List<Booking>> getMyBookings() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return [];

    try {
      final rows = await _sb
          .from('bookings')
          .select(_columns)
          .eq('user_id', uid)
          .order('booked_at', ascending: false) as List<dynamic>;
      final bookings =
          rows.map((r) => Booking.fromMap(r as Map<String, dynamic>)).toList();
      await _cache.cacheBookings(bookings);
      return bookings;
    } catch (_) {
      return _cache.getCachedBookings(uid);
    }
  }

  Future<Booking?> getBookingById(String id) async {
    try {
      final data = await _sb
          .from('bookings')
          .select(_columns)
          .eq('id', id)
          .maybeSingle();
      if (data == null) return null;
      final booking = await _ensureTicket(Booking.fromMap(data));
      await _cache.cacheBooking(booking);
      return booking;
    } catch (_) {
      return _cache.getCachedBooking(id);
    }
  }

  Future<Booking?> getBookingByReference(String ref) async {
    final data = await _sb
        .from('bookings')
        .select(_columns)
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
        : Map<String, dynamic>.from((result as List).first as Map);
    final booking = Booking.fromMap(map);
    await _cache.cacheBooking(booking);
    return booking;
  }

  /// Seat numbers already taken for this schedule on this date.
  /// Throws when the server cannot be reached so the UI does not show
  /// every seat as free.
  Future<List<int>> getBookedSeats({
    required String scheduleId,
    required DateTime travelDate,
  }) async {
    final dateStr = travelDate.toIso8601String().split('T').first;
    final res = await _sb.rpc('booked_seats', params: {
      '_schedule_id': scheduleId,
      '_travel_date': dateStr,
    });
    if (res is! List) {
      throw Exception('Could not load the seat map');
    }
    final seats = <int>[];
    for (final item in res) {
      final label = item is Map ? '${item.values.first}' : '$item';
      final seat = int.tryParse(label.trim());
      if (seat != null) seats.add(seat);
    }
    return seats;
  }

  Future<List<Booking>> getOperatorBookings({
    String? operatorId,
    String? statusFilter,
    String? scheduleId,
    DateTime? travelDate,
    int limit = 50,
    int offset = 0,
  }) async {
    var query = _sb.from('bookings').select(_columns);
    if (operatorId != null) query = query.eq('operator_id', operatorId);
    if (statusFilter != null) query = query.eq('status', statusFilter);
    if (scheduleId != null) query = query.eq('bus_id', scheduleId);
    if (travelDate != null) {
      query = query.eq(
          'travel_date', travelDate.toIso8601String().split('T').first);
    }

    final rows = await query
        .order('booked_at', ascending: false)
        .range(offset, offset + limit - 1) as List<dynamic>;
    return rows
        .map((r) => Booking.fromMap(r as Map<String, dynamic>))
        .toList();
  }

  Future<CheckInResult> checkInBooking(
    String bookingId, {
    String? busId,
    String? travelDate,
  }) async {
    final result = await _sb.rpc('check_in_booking', params: {
      '_booking_id': bookingId,
      if (busId != null) '_bus_id': busId,
      if (travelDate != null) '_travel_date': travelDate,
    });
    return CheckInResult.fromRpc(result);
  }

  Future<Booking> _ensureTicket(Booking booking) async {
    final signable = booking.status == 'Confirmed' || booking.status == 'Checked-in';
    if (!signable || (booking.ticketSig != null && booking.ticketSig!.isNotEmpty)) {
      return booking;
    }
    try {
      final response = await _sb.functions.invoke(
        'sign-ticket',
        body: {'booking_id': booking.id},
      );
      final data = response.data;
      if (response.status != 200 || data is! Map || data['ticket_payload'] == null) {
        return booking;
      }
      return booking.copyWithTicket(
        ticketRev: (data['ticket_rev'] as num?)?.toInt() ?? booking.ticketRev,
        ticketPayload: data['ticket_payload'] as String,
        ticketSig: data['ticket_sig'] as String,
        ticketKeyId: data['ticket_key_id'] as String,
      );
    } catch (_) {
      return booking;
    }
  }

  /// Live fee row. Checkout must show this; it is not a client constant.
  Future<FeeSettings> getFeeSettings() async {
    final row = await _sb
        .from('fee_settings')
        .select(
          'booking_fee_per_seat_zmw, operator_commission_enabled, operator_commission_rate',
        )
        .limit(1)
        .maybeSingle();
    if (row == null) {
      throw Exception('Booking fees are not configured.');
    }
    return FeeSettings.fromMap(row);
  }

  /// Asks the server to start mobile money. The amount is the booking's
  /// snapshotted total and is not sent by the client.
  Future<Map<String, dynamic>> initiatePayment({
    required String bookingId,
  }) async {
    final response = await _sb.functions.invoke(
      'initiate-payment',
      body: {'booking_id': bookingId},
    );
    final data = response.data;
    if (response.status != 200 || data is! Map) {
      final message = data is Map ? data['error']?.toString() : null;
      throw Exception(message ??
          'Payment initiation failed (status ${response.status})');
    }
    return Map<String, dynamic>.from(data);
  }
}
