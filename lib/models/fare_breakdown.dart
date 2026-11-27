/// Passenger charge and operator split.
///
/// [operatorCommissionRateFraction] is a share of the fare from 0 to 1
/// (0.10 means 10 percent). It is not a percent. Commission is zero while
/// [operatorCommissionEnabled] is false, even if a rate is stored.
class FareBreakdown {
  final double fareSubtotal;
  final double bookingFee;
  final double totalAmount;
  final double operatorCommission;
  final double operatorPayout;
  final double platformFee;

  const FareBreakdown({
    required this.fareSubtotal,
    required this.bookingFee,
    required this.totalAmount,
    required this.operatorCommission,
    required this.operatorPayout,
    required this.platformFee,
  });

  /// Preview from the live fee row. Matches `snapshot_booking_fees`.
  factory FareBreakdown.quote({
    required num farePerSeat,
    required int passengerCount,
    required num bookingFeePerSeatZmw,
    required bool operatorCommissionEnabled,
    required num operatorCommissionRateFraction,
  }) {
    final count = passengerCount < 1 ? 1 : passengerCount;
    final fareCents = _toCents(farePerSeat) * count;
    final feeCents = _toCents(bookingFeePerSeatZmw) * count;
    final commissionCents = operatorCommissionEnabled
        ? _commissionCents(fareCents, operatorCommissionRateFraction)
        : 0;
    return FareBreakdown(
      fareSubtotal: _fromCents(fareCents),
      bookingFee: _fromCents(feeCents),
      totalAmount: _fromCents(fareCents + feeCents),
      operatorCommission: _fromCents(commissionCents),
      operatorPayout: _fromCents(fareCents - commissionCents),
      platformFee: _fromCents(feeCents + commissionCents),
    );
  }

  /// Stored snapshot, or the legacy fallback when every fee column is null.
  factory FareBreakdown.fromSnapshot({
    required num busPrice,
    required int passengerCount,
    num? fareSubtotal,
    num? bookingFee,
    num? totalAmount,
    num? operatorCommission,
    num? operatorPayout,
    num? platformFee,
  }) {
    final count = passengerCount < 1 ? 1 : passengerCount;
    final fare = fareSubtotal?.toDouble() ?? _fromCents(_toCents(busPrice) * count);
    return FareBreakdown(
      fareSubtotal: fare,
      bookingFee: bookingFee?.toDouble() ?? 0,
      totalAmount: totalAmount?.toDouble() ?? fare,
      operatorCommission: operatorCommission?.toDouble() ?? 0,
      operatorPayout: operatorPayout?.toDouble() ?? fare,
      platformFee: platformFee?.toDouble() ?? 0,
    );
  }
}

class FeeSettings {
  final double bookingFeePerSeatZmw;
  final bool operatorCommissionEnabled;

  /// Fraction of the fare, from 0 to 1. Not a percent.
  final double operatorCommissionRateFraction;

  const FeeSettings({
    required this.bookingFeePerSeatZmw,
    required this.operatorCommissionEnabled,
    required this.operatorCommissionRateFraction,
  });

  factory FeeSettings.fromMap(Map<String, dynamic> map) {
    return FeeSettings(
      bookingFeePerSeatZmw: _readNum(map['booking_fee_per_seat_zmw']),
      operatorCommissionEnabled: _readBool(map['operator_commission_enabled']),
      operatorCommissionRateFraction: _readNum(map['operator_commission_rate']),
    );
  }
}

String formatKwacha(num amount) {
  final cents = _toCents(amount);
  final negative = cents < 0;
  final abs = negative ? -cents : cents;
  final whole = abs ~/ 100;
  final frac = abs % 100;
  final body = frac == 0 ? '$whole' : '$whole.${frac.toString().padLeft(2, '0')}';
  return negative ? '-K$body' : 'K$body';
}

int _toCents(num value) {
  final negative = value < 0;
  final scaled = (negative ? -value : value).toDouble() * 100;
  final cents = (scaled + 1e-8).round();
  return negative ? -cents : cents;
}

double _fromCents(int cents) => cents / 100;

/// `rateFraction` is N/10000 when stored as numeric(5,4).
int _commissionCents(int fareCents, num rateFraction) {
  final tenThousandths = (rateFraction.toDouble() * 10000 + 1e-8).round();
  final product = fareCents * tenThousandths;
  final negative = product < 0;
  final abs = negative ? -product : product;
  final rounded = (abs + 5000) ~/ 10000;
  return negative ? -rounded : rounded;
}

double _readNum(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final parsed = double.tryParse(value.trim());
    if (parsed != null) return parsed;
  }
  throw const FormatException('Expected a number');
}

bool _readBool(dynamic value) {
  if (value is bool) return value;
  if (value is String) {
    final text = value.trim().toLowerCase();
    if (text == 'true' || text == 't') return true;
    if (text == 'false' || text == 'f') return false;
  }
  if (value is num) return value != 0;
  throw const FormatException('Expected a boolean');
}
