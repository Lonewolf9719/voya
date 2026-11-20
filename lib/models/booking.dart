class Passenger {
  final String name;
  final String nrc;
  final String seatNumber;
  final String? phone;

  const Passenger({
    required this.name,
    required this.nrc,
    required this.seatNumber,
    this.phone,
  });

  factory Passenger.fromMap(Map<String, dynamic> map) {
    return Passenger(
      name: map['name'] as String? ?? '',
      nrc: map['nrc'] as String? ??
          map['idNumber'] as String? ??
          map['nrcNumber'] as String? ??
          '',
      seatNumber: (map['seatNumber'] ?? map['seat_number']) as String? ?? '',
      phone: map['phone'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'nrc': nrc,
    'idNumber': nrc,
    'seatNumber': seatNumber,
    if (phone != null) 'phone': phone,
  };
}

class Booking {
  final String id;
  final String userId;
  final String busId; // schedule id
  final String? operatorId;
  final String reference;
  final List<Passenger> passengers;
  final String? seatNumber;
  final int busPrice;
  final String? paymentProvider;
  final String? paymentPhone;
  final String? paymentTransactionId;
  final String status;
  final DateTime bookedAt;
  final String? departureId;
  final DateTime? travelDate;

  // Enriched fields (from joins)
  final String? operatorName;
  final String? origin;
  final String? destination;
  final String? departureTime;
  final String? arrivalTime;

  const Booking({
    required this.id,
    required this.userId,
    required this.busId,
    this.operatorId,
    required this.reference,
    required this.passengers,
    this.seatNumber,
    required this.busPrice,
    this.paymentProvider,
    this.paymentPhone,
    this.paymentTransactionId,
    required this.status,
    required this.bookedAt,
    this.departureId,
    this.travelDate,
    this.operatorName,
    this.origin,
    this.destination,
    this.departureTime,
    this.arrivalTime,
  });

  factory Booking.fromMap(Map<String, dynamic> map) {
    final scheduleData = map['bus_schedules'] as Map<String, dynamic>?;
    final operatorData = map['operators'] as Map<String, dynamic>?;

    List<Passenger> pax = [];
    final rawPax = map['passengers'];
    if (rawPax is List) {
      pax = rawPax.map((p) => Passenger.fromMap(p as Map<String, dynamic>)).toList();
    }

    return Booking(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      busId: (map['bus_id'] ?? map['schedule_id'] ?? '') as String,
      operatorId: map['operator_id'] as String?,
      reference: map['reference'] as String,
      passengers: pax,
      seatNumber: map['seat_number'] as String?,
      busPrice: ((map['bus_price'] ?? map['unit_price']) as num?)?.toInt() ?? 0,
      paymentProvider: map['payment_provider'] as String?,
      paymentPhone: map['payment_phone'] as String?,
      paymentTransactionId: map['payment_transaction_id'] as String?,
      status: map['status'] as String? ?? 'Pending Payment',
      bookedAt: DateTime.parse(map['booked_at'] as String),
      departureId: map['departure_id'] as String?,
      travelDate: map['travel_date'] != null
          ? DateTime.parse(map['travel_date'] as String)
          : null,
      operatorName: operatorData?['name'] as String? ?? map['bus_operator'] as String?,
      origin: scheduleData?['origin'] as String? ?? map['bus_origin'] as String?,
      destination: scheduleData?['destination'] as String? ??
          map['bus_destination'] as String?,
      departureTime: scheduleData?['departure_time'] as String? ??
          map['bus_departure_time'] as String?,
      arrivalTime: scheduleData?['arrival_time'] as String? ??
          map['bus_arrival_time'] as String?,
    );
  }

  // Convenience alias for reference field
  String get bookingReference => reference;

  // Total fare across all passengers
  int get totalAmount => busPrice * passengerCount;

  String get priceFormatted => 'K${busPrice.toStringAsFixed(0)}';
  int get passengerCount => passengers.isEmpty ? 1 : passengers.length;

  String get statusColor {
    switch (status) {
      case 'Confirmed': return '#16A34A';
      case 'Cancelled': return '#DC2626';
      case 'Completed': return '#6B7280';
      case 'Checked-in': return '#2563EB';
      case 'No-show': return '#9CA3AF';
      default: return '#6B7280';
    }
  }

  bool get isCancellable =>
      (status == 'Confirmed' ||
          status == 'Pending Payment' ||
          status == 'Payment Failed') &&
      (travelDate == null || travelDate!.isAfter(DateTime.now()));
}
