import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/booking.dart';
import '../models/bus_schedule.dart';
import '../models/operator.dart';

/// SQLite-backed read-through cache.
///
/// Usage pattern in each service:
///   1. Try Supabase fetch.
///   2. On success → call the matching cache* method, return live data.
///   3. On error / offline → call the matching getCached* method, return stale data.
///
/// Available-seats figures are intentionally kept in the cache so the
/// schedule card can render, but any booking flow must always fetch live
/// availability from Supabase.
class CacheService {
  static CacheService? _instance;
  static Database? _db;

  CacheService._();
  static CacheService get instance => _instance ??= CacheService._();

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  // ---------------------------------------------------------------------------
  // Init
  // ---------------------------------------------------------------------------

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = '$dbPath/voya_cache.db';
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS schedules (
        id            TEXT PRIMARY KEY,
        operator_id   TEXT NOT NULL,
        operator_name TEXT NOT NULL,
        origin        TEXT NOT NULL,
        destination   TEXT NOT NULL,
        departure_time TEXT NOT NULL,
        arrival_time   TEXT NOT NULL,
        duration       TEXT NOT NULL,
        price          INTEGER NOT NULL,
        bus_class      TEXT NOT NULL,
        total_seats    INTEGER NOT NULL,
        available_seats INTEGER NOT NULL,
        is_active      INTEGER NOT NULL DEFAULT 1,
        cached_at      INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookings (
        id               TEXT PRIMARY KEY,
        user_id          TEXT NOT NULL,
        bus_id           TEXT NOT NULL,
        operator_id      TEXT,
        reference        TEXT NOT NULL,
        passengers       TEXT NOT NULL,
        seat_number      TEXT,
        bus_price        INTEGER NOT NULL,
        payment_provider TEXT,
        payment_phone    TEXT,
        status           TEXT NOT NULL,
        booked_at        TEXT NOT NULL,
        departure_id     TEXT,
        travel_date      TEXT,
        operator_name    TEXT,
        origin           TEXT,
        destination      TEXT,
        departure_time   TEXT,
        arrival_time     TEXT,
        cached_at        INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS operators (
        id        TEXT PRIMARY KEY,
        name      TEXT NOT NULL,
        logo_url  TEXT,
        phone     TEXT,
        email     TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        cached_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cache_meta (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // Schedules
  // ---------------------------------------------------------------------------

  Future<void> cacheSchedules(List<BusSchedule> schedules) async {
    final db = await database;
    final batch = db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final s in schedules) {
      batch.insert('schedules', {
        'id': s.id,
        'operator_id': s.operatorId,
        'operator_name': s.operatorName,
        'origin': s.origin,
        'destination': s.destination,
        'departure_time': s.departureTime,
        'arrival_time': s.arrivalTime,
        'duration': s.duration,
        'price': s.price,
        'bus_class': s.busClass,
        'total_seats': s.totalSeats,
        'available_seats': s.availableSeats,
        'is_active': s.isActive ? 1 : 0,
        'cached_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    await setMeta('schedules_synced_at', now.toString());
  }

  Future<List<BusSchedule>> getCachedSchedules({
    required String origin,
    required String destination,
  }) async {
    final db = await database;
    final rows = await db.query(
      'schedules',
      where: 'LOWER(origin) = LOWER(?) AND LOWER(destination) = LOWER(?) AND is_active = 1',
      whereArgs: [origin, destination],
      orderBy: 'departure_time ASC',
    );
    return rows.map((r) => BusSchedule(
      id: r['id'] as String,
      operatorId: r['operator_id'] as String,
      operatorName: r['operator_name'] as String,
      origin: r['origin'] as String,
      destination: r['destination'] as String,
      departureTime: r['departure_time'] as String,
      arrivalTime: r['arrival_time'] as String,
      duration: r['duration'] as String,
      price: r['price'] as int,
      busClass: r['bus_class'] as String,
      totalSeats: r['total_seats'] as int,
      availableSeats: r['available_seats'] as int,
      isActive: (r['is_active'] as int) == 1,
    )).toList();
  }

  // ---------------------------------------------------------------------------
  // Bookings
  // ---------------------------------------------------------------------------

  Future<void> cacheBookings(List<Booking> bookings) async {
    final db = await database;
    final batch = db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final b in bookings) {
      batch.insert('bookings', _bookingToRow(b, now),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    await setMeta('bookings_synced_at', now.toString());
  }

  Future<void> cacheBooking(Booking booking) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('bookings', _bookingToRow(booking, now),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Booking>> getCachedBookings(String userId) async {
    final db = await database;
    final rows = await db.query('bookings',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'booked_at DESC');
    return rows.map(_rowToBooking).toList();
  }

  Future<Booking?> getCachedBooking(String bookingId) async {
    final db = await database;
    final rows =
        await db.query('bookings', where: 'id = ?', whereArgs: [bookingId]);
    return rows.isEmpty ? null : _rowToBooking(rows.first);
  }

  Map<String, Object?> _bookingToRow(Booking b, int nowMs) => {
    'id': b.id,
    'user_id': b.userId,
    'bus_id': b.busId,
    'operator_id': b.operatorId,
    'reference': b.reference,
    'passengers': jsonEncode(b.passengers.map((p) => p.toMap()).toList()),
    'seat_number': b.seatNumber,
    'bus_price': b.busPrice,
    'payment_provider': b.paymentProvider,
    'payment_phone': b.paymentPhone,
    'status': b.status,
    'booked_at': b.bookedAt.toIso8601String(),
    'departure_id': b.departureId,
    'travel_date': b.travelDate?.toIso8601String(),
    'operator_name': b.operatorName,
    'origin': b.origin,
    'destination': b.destination,
    'departure_time': b.departureTime,
    'arrival_time': b.arrivalTime,
    'cached_at': nowMs,
  };

  Booking _rowToBooking(Map<String, Object?> r) {
    final rawPax = r['passengers'] as String? ?? '[]';
    final paxList = (jsonDecode(rawPax) as List)
        .map((p) => Passenger.fromMap(p as Map<String, dynamic>))
        .toList();
    return Booking(
      id: r['id'] as String,
      userId: r['user_id'] as String,
      busId: r['bus_id'] as String,
      operatorId: r['operator_id'] as String?,
      reference: r['reference'] as String,
      passengers: paxList,
      seatNumber: r['seat_number'] as String?,
      busPrice: r['bus_price'] as int,
      paymentProvider: r['payment_provider'] as String?,
      paymentPhone: r['payment_phone'] as String?,
      status: r['status'] as String,
      bookedAt: DateTime.parse(r['booked_at'] as String),
      departureId: r['departure_id'] as String?,
      travelDate: r['travel_date'] != null
          ? DateTime.parse(r['travel_date'] as String)
          : null,
      operatorName: r['operator_name'] as String?,
      origin: r['origin'] as String?,
      destination: r['destination'] as String?,
      departureTime: r['departure_time'] as String?,
      arrivalTime: r['arrival_time'] as String?,
    );
  }

  // ---------------------------------------------------------------------------
  // Operators
  // ---------------------------------------------------------------------------

  Future<void> cacheOperator(BusOperator operator) async {
    final db = await database;
    await db.insert('operators', {
      'id': operator.id,
      'name': operator.name,
      'logo_url': operator.logoUrl,
      'phone': operator.phone,
      'email': operator.email,
      'is_active': operator.isActive ? 1 : 0,
      'cached_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<BusOperator?> getCachedOperator(String id) async {
    final db = await database;
    final rows =
        await db.query('operators', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final r = rows.first;
    return BusOperator(
      id: r['id'] as String,
      name: r['name'] as String,
      logoUrl: r['logo_url'] as String?,
      phone: r['phone'] as String?,
      email: r['email'] as String?,
      isActive: (r['is_active'] as int) == 1,
    );
  }

  // ---------------------------------------------------------------------------
  // Meta (last sync timestamps)
  // ---------------------------------------------------------------------------

  Future<void> setMeta(String key, String value) async {
    final db = await database;
    await db.insert('cache_meta', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getMeta(String key) async {
    final db = await database;
    final rows =
        await db.query('cache_meta', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  /// Returns the DateTime of the last successful sync for [key],
  /// or null if never synced.
  Future<DateTime?> getLastSyncTime(String key) async {
    final val = await getMeta('${key}_synced_at');
    if (val == null) return null;
    final ms = int.tryParse(val);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Returns true if the cache for [key] is older than [maxAge] (or never set).
  Future<bool> isStale(String key, {Duration maxAge = const Duration(hours: 12)}) async {
    final last = await getLastSyncTime(key);
    if (last == null) return true;
    return DateTime.now().difference(last) > maxAge;
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('schedules');
    await db.delete('bookings');
    await db.delete('operators');
    await db.delete('cache_meta');
  }
}
