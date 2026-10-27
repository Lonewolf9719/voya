class BusSchedule {
  final String id;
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
  final bool isActive;

  const BusSchedule({
    required this.id,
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
    this.isActive = true,
  });

  factory BusSchedule.fromMap(Map<String, dynamic> map) {
    final opData = map['operators'] as Map<String, dynamic>?;
    return BusSchedule(
      id: map['id'] as String,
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
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'operator_id': operatorId,
    'origin': origin,
    'destination': destination,
    'departure_time': departureTime,
    'arrival_time': arrivalTime,
    'duration': duration,
    'price': price,
    'bus_class': busClass,
    'total_seats': totalSeats,
    'available_seats': availableSeats,
    'is_active': isActive,
  };

  String get priceFormatted => 'K${price.toStringAsFixed(0)}';
}
