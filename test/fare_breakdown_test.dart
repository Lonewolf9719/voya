import 'package:flutter_test/flutter_test.dart';
import 'package:voya/models/booking.dart';
import 'package:voya/models/fare_breakdown.dart';

void main() {
  test('the default booking fee is per seat and the operator keeps the fare', () {
    final quote = FareBreakdown.quote(
      farePerSeat: 150,
      passengerCount: 2,
      bookingFeePerSeatZmw: 20,
      operatorCommissionEnabled: false,
      operatorCommissionRateFraction: 0,
    );
    expect(quote.fareSubtotal, 300);
    expect(quote.bookingFee, 40);
    expect(quote.totalAmount, 340);
    expect(quote.operatorCommission, 0);
    expect(quote.operatorPayout, 300);
    expect(quote.platformFee, 40);
  });

  test('a stored commission rate does nothing while commission is off', () {
    final quote = FareBreakdown.quote(
      farePerSeat: 150,
      passengerCount: 2,
      bookingFeePerSeatZmw: 20,
      operatorCommissionEnabled: false,
      operatorCommissionRateFraction: 0.10,
    );
    expect(quote.operatorCommission, 0);
    expect(quote.operatorPayout, 300);
    expect(quote.platformFee, 40);
    expect(quote.totalAmount, 340);
  });

  test('commission is a fraction of the fare and the platform keeps both', () {
    final quote = FareBreakdown.quote(
      farePerSeat: 100,
      passengerCount: 3,
      bookingFeePerSeatZmw: 30,
      operatorCommissionEnabled: true,
      operatorCommissionRateFraction: 0.10,
    );
    expect(quote.fareSubtotal, 300);
    expect(quote.bookingFee, 90);
    expect(quote.totalAmount, 390);
    expect(quote.operatorCommission, 30);
    expect(quote.operatorPayout, 270);
    expect(quote.platformFee, 120);
  });

  test('commission rounds half away from zero to the ngwee', () {
    final quote = FareBreakdown.quote(
      farePerSeat: 100.01,
      passengerCount: 1,
      bookingFeePerSeatZmw: 20.5,
      operatorCommissionEnabled: true,
      operatorCommissionRateFraction: 0.155,
    );
    expect(quote.fareSubtotal, 100.01);
    expect(quote.bookingFee, 20.5);
    expect(quote.operatorCommission, 15.50);
    expect(quote.operatorPayout, 84.51);
    expect(quote.platformFee, 36);
    expect(quote.totalAmount, 120.51);
  });

  test('null snapshots fall back to the fare times seats', () {
    final amounts = FareBreakdown.fromSnapshot(
      busPrice: 80,
      passengerCount: 2,
    );
    expect(amounts.fareSubtotal, 160);
    expect(amounts.bookingFee, 0);
    expect(amounts.totalAmount, 160);
    expect(amounts.operatorCommission, 0);
    expect(amounts.operatorPayout, 160);
    expect(amounts.platformFee, 0);
  });

  test('an empty passenger list still counts as one seat', () {
    final amounts = FareBreakdown.fromSnapshot(
      busPrice: 80,
      passengerCount: 0,
    );
    expect(amounts.fareSubtotal, 80);
    expect(amounts.totalAmount, 80);
  });

  test('a stored snapshot is not recomputed', () {
    final amounts = FareBreakdown.fromSnapshot(
      busPrice: 150,
      passengerCount: 2,
      fareSubtotal: 300,
      bookingFee: 40,
      totalAmount: 340,
      operatorCommission: 0,
      operatorPayout: 300,
      platformFee: 40,
    );
    expect(amounts.totalAmount, 340);
    expect(amounts.bookingFee, 40);
    expect(amounts.operatorPayout, 300);
  });

  test('Booking reads numeric strings and legacy nulls', () {
    final snap = Booking.fromMap({
      'id': '1',
      'user_id': 'u',
      'bus_id': 'b',
      'reference': 'AB12',
      'bus_price': 150,
      'passengers': [
        {'name': 'A', 'seatNumber': '1'},
        {'name': 'B', 'seatNumber': '2'},
      ],
      'status': 'Confirmed',
      'booked_at': '2026-11-27T10:00:00Z',
      'fare_subtotal': '300.00',
      'booking_fee': '40.00',
      'total_amount': '340.00',
      'operator_commission': '0',
      'operator_payout': '300',
      'platform_fee': '40',
    });
    expect(snap.totalAmount, 340);
    expect(snap.amounts.bookingFee, 40);
    expect(snap.amounts.operatorPayout, 300);

    final legacy = Booking.fromMap({
      'id': '2',
      'user_id': 'u',
      'bus_id': 'b',
      'reference': 'CD34',
      'bus_price': 80,
      'passengers': [
        {'name': 'A', 'seatNumber': '1'},
        {'name': 'B', 'seatNumber': '2'},
      ],
      'status': 'Confirmed',
      'booked_at': '2026-11-27T10:00:00Z',
    });
    expect(legacy.totalAmount, 160);
    expect(legacy.amounts.bookingFee, 0);
    expect(legacy.amounts.operatorCommission, 0);
    expect(legacy.amounts.operatorPayout, 160);
    expect(legacy.amounts.platformFee, 0);
    expect(formatKwacha(legacy.totalAmount), 'K160');
    expect(formatKwacha(120.51), 'K120.51');
  });
}
