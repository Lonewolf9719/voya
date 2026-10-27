/// Represents a per-date departure row from the `departures` table.
/// This is the result of a search_departures() RPC call.
class Departure {
  final String scheduleId;
  final String? departureId; // null if nobody has booked that date yet
  final String operatorId;
  final String operatorName;
  final String origin;
  final String destination;
  final String departureTime;
  final String arrivalTime;
  final String duration;
  final int price;
  final String busClass;
  final int totalSeats;
  final int availableSeats;
  final DateTime travelDate;

  const Departure({
    required this.scheduleId,
    this.departureId,
    required this.operatorId,
    required this.operatorName,
    required this.origin,
    required this.destination,
    required this.departureTime,
    required this.arrivalTime,
    required this.duration,
    required this.price,
    required this.busClass,
    required this.totalSeats,
    required this.availableSeats,
    required this.travelDate,
  });

  factory Departure.fromMap(Map<String, dynamic> map) {
    return Departure(
      scheduleId: map['schedule_id'] as String,
      departureId: map['departure_id'] as String?,
      operatorId: map['operator_id'] as String,
      operatorName: map['operator_name'] as String? ?? '',
      origin: map['origin'] as String,
      destination: map['destination'] as String,
      departureTime: map['departure_time'] as String,
      arrivalTime: map['arrival_time'] as String,
      duration: map['duration'] as String,
      price: (map['price'] as num).toInt(),
      busClass: map['bus_class'] as String? ?? 'Economy',
      totalSeats: (map['total_seats'] as num).toInt(),
      availableSeats: (map['available_seats'] as num).toInt(),
      travelDate: DateTime.parse(map['travel_date'] as String),
    );
  }

  /// Fall back to schedule-level data for cases where search_departures() is
  /// not yet deployed and we are reading from bus_schedules directly.
  factory Departure.fromSchedule(Map<String, dynamic> map, DateTime date) {
    final opData = map['operators'] as Map<String, dynamic>?;
    return Departure(
      scheduleId: map['id'] as String,
      departureId: null,
      operatorId: map['operator_id'] as String,
      operatorName: opData?['name'] as String? ?? '',
      origin: map['origin'] as String,
      destination: map['destination'] as String,
      departureTime: map['departure_time'] as String,
      arrivalTime: map['arrival_time'] as String,
      duration: map['duration'] as String,
      price: (map['price'] as num).toInt(),
      busClass: map['bus_class'] as String? ?? 'Economy',
      totalSeats: (map['total_seats'] as num).toInt(),
      availableSeats: (map['available_seats'] as num).toInt(),
      travelDate: date,
    );
  }

  String get priceFormatted => 'K${price.toStringAsFixed(0)}';
  bool get hasAvailability => availableSeats > 0;
}
