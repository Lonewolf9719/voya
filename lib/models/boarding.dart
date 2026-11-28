class ManifestPassenger {
  final String bookingId;
  final String reference;
  final List<String> seats;
  final int ticketRev;
  final String status;
  final String displayName;
  final String nrcLast4;

  const ManifestPassenger({
    required this.bookingId,
    required this.reference,
    required this.seats,
    required this.ticketRev,
    required this.status,
    required this.displayName,
    required this.nrcLast4,
  });

  factory ManifestPassenger.fromMap(Map<String, dynamic> map) {
    final seatsRaw = map['seats'];
    final seats = <String>[];
    if (seatsRaw is List) {
      for (final seat in seatsRaw) {
        final label = '$seat'.trim();
        if (label.isNotEmpty) seats.add(label);
      }
    }
    return ManifestPassenger(
      bookingId: map['booking_id'] as String,
      reference: (map['reference'] as String? ?? '').toUpperCase(),
      seats: seats,
      ticketRev: (map['ticket_rev'] as num?)?.toInt() ?? 1,
      status: map['status'] as String? ?? '',
      displayName: map['display_name'] as String? ?? 'Passenger',
      nrcLast4: map['nrc_last4'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'booking_id': bookingId,
        'reference': reference,
        'seats': seats,
        'ticket_rev': ticketRev,
        'status': status,
        'display_name': displayName,
        'nrc_last4': nrcLast4,
      };
}

class ManifestSnapshot {
  final String scheduleId;
  final String operatorId;
  final String busId;
  final String travelDate;
  final String origin;
  final String destination;
  final String departureTime;
  final String operatorName;
  final DateTime downloadedAt;
  final List<ManifestPassenger> passengers;

  const ManifestSnapshot({
    required this.scheduleId,
    required this.operatorId,
    required this.busId,
    required this.travelDate,
    required this.origin,
    required this.destination,
    required this.departureTime,
    required this.operatorName,
    required this.downloadedAt,
    required this.passengers,
  });

  factory ManifestSnapshot.fromMap(
    Map<String, dynamic> map, {
    DateTime? downloadedAt,
  }) {
    final raw = map['passengers'];
    final passengers = <ManifestPassenger>[];
    if (raw is List) {
      for (final row in raw) {
        if (row is Map) {
          passengers.add(ManifestPassenger.fromMap(Map<String, dynamic>.from(row)));
        }
      }
    }
    final stored = map['downloaded_at'];
    return ManifestSnapshot(
      scheduleId: '${map['schedule_id']}',
      operatorId: '${map['operator_id']}',
      busId: '${map['bus_id']}',
      travelDate: '${map['travel_date']}'.split('T').first,
      origin: map['origin'] as String? ?? '',
      destination: map['destination'] as String? ?? '',
      departureTime: map['departure_time'] as String? ?? '',
      operatorName: map['operator_name'] as String? ?? '',
      downloadedAt: downloadedAt ??
          (stored is String ? DateTime.tryParse(stored) : null) ??
          DateTime.now(),
      passengers: passengers,
    );
  }

  Map<String, dynamic> toJson() => {
        'schedule_id': scheduleId,
        'operator_id': operatorId,
        'bus_id': busId,
        'travel_date': travelDate,
        'origin': origin,
        'destination': destination,
        'departure_time': departureTime,
        'operator_name': operatorName,
        'downloaded_at': downloadedAt.toIso8601String(),
        'passengers': passengers.map((row) => row.toJson()).toList(),
      };

  ManifestPassenger? byBookingId(String id) {
    for (final passenger in passengers) {
      if (passenger.bookingId == id) return passenger;
    }
    return null;
  }

  ManifestPassenger? byReference(String reference) {
    final wanted = reference.trim().toUpperCase();
    for (final passenger in passengers) {
      if (passenger.reference == wanted) return passenger;
    }
    return null;
  }
}

class PendingCheckIn {
  final String clientEventId;
  final String bookingId;
  final String operatorId;
  final String busId;
  final String travelDate;
  final String deviceId;
  final DateTime scannedAt;
  final int ticketRev;
  final String? reference;
  final bool synced;
  final String? serverResult;

  const PendingCheckIn({
    required this.clientEventId,
    required this.bookingId,
    required this.operatorId,
    required this.busId,
    required this.travelDate,
    required this.deviceId,
    required this.scannedAt,
    required this.ticketRev,
    this.reference,
    required this.synced,
    this.serverResult,
  });

  bool get countsAsLocalAcceptance {
    return serverResult == null || serverResult == 'accepted' || serverResult == 'duplicate';
  }

  Map<String, dynamic> toEvent() => {
        'client_event_id': clientEventId,
        'booking_id': bookingId,
        'operator_id': operatorId,
        'bus_id': busId,
        'ticket_rev': ticketRev,
        'device_id': deviceId,
        'scanned_at': scannedAt.toUtc().toIso8601String(),
      };
}

class CheckInResult {
  final String result;
  final String? reason;

  const CheckInResult({required this.result, this.reason});

  factory CheckInResult.fromRpc(dynamic raw) {
    final map = raw is Map<String, dynamic>
        ? raw
        : Map<String, dynamic>.from(raw as Map);
    return CheckInResult(
      result: map['check_in_result'] as String? ?? 'rejected',
      reason: map['check_in_reason'] as String?,
    );
  }
}
