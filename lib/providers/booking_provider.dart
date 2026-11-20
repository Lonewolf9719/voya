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

// Selected seat numbers (integer seat numbers, e.g. [1, 3, 5])
final selectedSeatsProvider = StateProvider<List<int>>((ref) => []);

// Booked seat numbers for a given schedule (for the seat picker UI)
final bookedSeatsProvider =
    FutureProvider.autoDispose.family<List<int>, String>((ref, scheduleId) async {
  return ref.read(bookingServiceProvider).getBookedSeats(scheduleId);
});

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
    String paymentPhone = '',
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

// Operator bookings — filter is null for "All"
final operatorBookingFilterProvider = StateProvider<String?>((ref) => null);

final operatorBookingsProvider =
    FutureProvider.autoDispose.family<List<Booking>, String>((ref, operatorId) async {
  final filter = ref.watch(operatorBookingFilterProvider);
  return ref.read(bookingServiceProvider).getOperatorBookings(
        operatorId: operatorId,
        statusFilter: filter, // null → no filter
      );
});
