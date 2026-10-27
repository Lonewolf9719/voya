import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/booking.dart';
import '../models/departure.dart';
import '../services/booking_service.dart';

final bookingServiceProvider =
    Provider<BookingService>((ref) => BookingService());

// The departure selected by the user to book
final selectedDepartureProvider = StateProvider<Departure?>((ref) => null);

// Number of passengers chosen
final passengerCountProvider = StateProvider<int>((ref) => 1);

// Selected seat labels (e.g. ['1A', '1B'])
final selectedSeatsProvider = StateProvider<List<String>>((ref) => []);

// My bookings list
final myBookingsProvider =
    AsyncNotifierProvider<MyBookingsNotifier, List<Booking>>(
        MyBookingsNotifier.new);

class MyBookingsNotifier extends AsyncNotifier<List<Booking>> {
  @override
  Future<List<Booking>> build() async {
    return ref.read(bookingServiceProvider).getMyBookings();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
        () => ref.read(bookingServiceProvider).getMyBookings());
  }

  Future<Booking> create({
    required String scheduleId,
    required DateTime travelDate,
    required List<Passenger> passengers,
    required String paymentProvider,
    required String paymentPhone,
  }) async {
    final booking = await ref.read(bookingServiceProvider).createBooking(
          scheduleId: scheduleId,
          travelDate: travelDate,
          passengers: passengers,
          paymentProvider: paymentProvider,
          paymentPhone: paymentPhone,
        );
    ref.invalidateSelf();
    return booking;
  }

  Future<void> cancel(String bookingId) async {
    await ref.read(bookingServiceProvider).cancelBooking(bookingId);
    ref.invalidateSelf();
  }
}

// Operator bookings (with status filter)
final operatorBookingFilterProvider = StateProvider<String>((ref) => 'All');

final operatorBookingsProvider =
    FutureProvider.autoDispose.family<List<Booking>, String>((ref, operatorId) async {
  final filter = ref.watch(operatorBookingFilterProvider);
  return ref.read(bookingServiceProvider).getOperatorBookings(
        operatorId: operatorId,
        statusFilter: filter == 'All' ? null : filter,
      );
});
