import 'dart:convert';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/boarding.dart';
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
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dbPath = await getDatabasesPath();
    final path = '$dbPath/voya_cache.db';
    final db = await openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Version 1 stored NRC and phone numbers in plaintext.
          await db.delete('bookings');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE bookings ADD COLUMN fare_subtotal REAL');
          await db.execute('ALTER TABLE bookings ADD COLUMN booking_fee REAL');
          await db.execute('ALTER TABLE bookings ADD COLUMN total_amount REAL');
          await db.execute('ALTER TABLE bookings ADD COLUMN operator_commission REAL');
          await db.execute('ALTER TABLE bookings ADD COLUMN operator_payout REAL');
          await db.execute('ALTER TABLE bookings ADD COLUMN platform_fee REAL');
        }
        if (oldVersion < 4) {
          await _createBoardingTables(db);
          await db.execute('ALTER TABLE bookings ADD COLUMN ticket_rev INTEGER NOT NULL DEFAULT 1');
          await db.execute('ALTER TABLE bookings ADD COLUMN ticket_payload TEXT');
          await db.execute('ALTER TABLE bookings ADD COLUMN ticket_sig TEXT');
          await db.execute('ALTER TABLE bookings ADD COLUMN ticket_key_id TEXT');
        }
      },
    );
    await _purgeBoarding(db);
    return db;
  }

  Future<void> _createBoardingTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS manifests (
        schedule_id   TEXT NOT NULL,
        travel_date   TEXT NOT NULL,
        downloaded_at INTEGER NOT NULL,
        payload       TEXT NOT NULL,
        PRIMARY KEY (schedule_id, travel_date)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_check_ins (
        client_event_id TEXT PRIMARY KEY,
        booking_id      TEXT NOT NULL,
        operator_id     TEXT NOT NULL,
        bus_id          TEXT NOT NULL,
        travel_date     TEXT NOT NULL,
        device_id       TEXT NOT NULL,
        scanned_at      TEXT NOT NULL,
        ticket_rev      INTEGER NOT NULL,
        reference       TEXT,
        synced          INTEGER NOT NULL DEFAULT 0,
        server_result   TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ticket_keys (
        key_id     TEXT PRIMARY KEY,
        public_key TEXT NOT NULL
      )
    ''');
  }

  Future<void> _purgeBoarding(Database db) async {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 2));
    await db.delete(
      'manifests',
      where: 'downloaded_at < ?',
      whereArgs: [cutoff.millisecondsSinceEpoch],
    );
    await db.delete(
      'pending_check_ins',
      where: 'scanned_at < ?',
      whereArgs: [cutoff.toIso8601String()],
    );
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
        fare_subtotal    REAL,
        booking_fee      REAL,
        total_amount     REAL,
        operator_commission REAL,
        operator_payout  REAL,
        platform_fee     REAL,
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
        ticket_rev       INTEGER NOT NULL DEFAULT 1,
        ticket_payload   TEXT,
        ticket_sig       TEXT,
        ticket_key_id    TEXT,
        cached_at        INTEGER NOT NULL
      )
    ''');
    await _createBoardingTables(db);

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
      batch.insert('bookings', await _bookingToRow(b, now),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
    await setMeta('bookings_synced_at', now.toString());
  }

  Future<void> cacheBooking(Booking booking) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('bookings', await _bookingToRow(booking, now),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Booking>> getCachedBookings(String userId) async {
    final db = await database;
    final rows = await db.query('bookings',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'booked_at DESC');
    return Future.wait(rows.map(_rowToBooking));
  }

  Future<Booking?> getCachedBooking(String bookingId) async {
    final db = await database;
    final rows =
        await db.query('bookings', where: 'id = ?', whereArgs: [bookingId]);
    return rows.isEmpty ? null : _rowToBooking(rows.first);
  }

  Future<Map<String, Object?>> _bookingToRow(Booking b, int nowMs) async {
    final pii = _CachePii.instance;
    final passengers = jsonEncode(b.passengers.map((p) => p.toMap()).toList());
    return {
    'id': b.id,
    'user_id': b.userId,
    'bus_id': b.busId,
    'operator_id': b.operatorId,
    'reference': b.reference,
    'passengers': await pii.protect(passengers),
    'seat_number': b.seatNumber,
    'bus_price': b.busPrice,
    'fare_subtotal': b.fareSubtotal,
    'booking_fee': b.bookingFee,
    'total_amount': b.chargedTotal,
    'operator_commission': b.operatorCommission,
    'operator_payout': b.operatorPayout,
    'platform_fee': b.platformFee,
    'payment_provider': b.paymentProvider,
    'payment_phone': await pii.protect(b.paymentPhone ?? ''),
    'status': b.status,
    'booked_at': b.bookedAt.toIso8601String(),
    'departure_id': b.departureId,
    'travel_date': b.travelDate?.toIso8601String(),
    'operator_name': b.operatorName,
    'origin': b.origin,
    'destination': b.destination,
    'departure_time': b.departureTime,
    'arrival_time': b.arrivalTime,
    'ticket_rev': b.ticketRev,
    'ticket_payload': b.ticketPayload,
    'ticket_sig': b.ticketSig,
    'ticket_key_id': b.ticketKeyId,
    'cached_at': nowMs,
  };
  }

  Future<Booking> _rowToBooking(Map<String, Object?> r) async {
    final pii = _CachePii.instance;
    final rawPax = await pii.reveal(r['passengers'] as String? ?? '');
    final phone = await pii.reveal(r['payment_phone'] as String? ?? '');
    final paxList = (jsonDecode(rawPax.isEmpty ? '[]' : rawPax) as List)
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
      fareSubtotal: (r['fare_subtotal'] as num?)?.toDouble(),
      bookingFee: (r['booking_fee'] as num?)?.toDouble(),
      chargedTotal: (r['total_amount'] as num?)?.toDouble(),
      operatorCommission: (r['operator_commission'] as num?)?.toDouble(),
      operatorPayout: (r['operator_payout'] as num?)?.toDouble(),
      platformFee: (r['platform_fee'] as num?)?.toDouble(),
      paymentProvider: r['payment_provider'] as String?,
      paymentPhone: phone.isEmpty ? null : phone,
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
      ticketRev: (r['ticket_rev'] as num?)?.toInt() ?? 1,
      ticketPayload: r['ticket_payload'] as String?,
      ticketSig: r['ticket_sig'] as String?,
      ticketKeyId: r['ticket_key_id'] as String?,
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
    await db.delete('manifests');
    await db.delete('pending_check_ins');
    await db.delete('ticket_keys');
    await _CachePii.instance.deleteKey();
  }

  Future<void> saveManifest(ManifestSnapshot snapshot) async {
    final db = await database;
    final protected = await _CachePii.instance.protect(jsonEncode(snapshot.toJson()));
    await db.insert('manifests', {
      'schedule_id': snapshot.scheduleId,
      'travel_date': snapshot.travelDate,
      'downloaded_at': snapshot.downloadedAt.millisecondsSinceEpoch,
      'payload': protected,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<ManifestSnapshot?> getManifest(String scheduleId, String travelDate) async {
    final db = await database;
    final rows = await db.query(
      'manifests',
      where: 'schedule_id = ? AND travel_date = ?',
      whereArgs: [scheduleId, travelDate],
    );
    if (rows.isEmpty) return null;
    final raw = await _CachePii.instance.reveal(rows.first['payload'] as String? ?? '');
    if (raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return ManifestSnapshot.fromMap(Map<String, dynamic>.from(decoded));
  }

  Future<void> saveTicketKey(String keyId, String publicKey) async {
    final db = await database;
    await db.insert('ticket_keys', {
      'key_id': keyId,
      'public_key': publicKey,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, Uint8List>> ticketKeys() async {
    final db = await database;
    final rows = await db.query('ticket_keys');
    final keys = <String, Uint8List>{};
    for (final row in rows) {
      final keyId = row['key_id'] as String?;
      final publicKey = row['public_key'] as String?;
      if (keyId == null || publicKey == null) continue;
      final decoded = _decodeKey(publicKey);
      if (decoded != null) keys[keyId] = decoded;
    }
    return keys;
  }

  Uint8List? _decodeKey(String value) {
    try {
      final normalized = value.trim();
      final padded = normalized.length % 4 == 0
          ? normalized
          : normalized + ('=' * (4 - normalized.length % 4));
      final bytes = base64Url.decode(padded);
      if (bytes.length != 32) return null;
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<void> queueCheckIn(PendingCheckIn event) async {
    final db = await database;
    await db.insert('pending_check_ins', {
      'client_event_id': event.clientEventId,
      'booking_id': event.bookingId,
      'operator_id': event.operatorId,
      'bus_id': event.busId,
      'travel_date': event.travelDate,
      'device_id': event.deviceId,
      'scanned_at': event.scannedAt.toUtc().toIso8601String(),
      'ticket_rev': event.ticketRev,
      'reference': event.reference,
      'synced': event.synced ? 1 : 0,
      'server_result': event.serverResult,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<PendingCheckIn>> unsyncedCheckIns() async {
    final db = await database;
    final rows = await db.query(
      'pending_check_ins',
      where: 'synced = 0',
      orderBy: 'scanned_at ASC',
    );
    return rows.map(_pendingFromRow).toList();
  }

  Future<PendingCheckIn?> localAcceptance(String bookingId) async {
    final db = await database;
    final rows = await db.query(
      'pending_check_ins',
      where: 'booking_id = ? AND (server_result IS NULL OR server_result IN (?, ?))',
      whereArgs: [bookingId, 'accepted', 'duplicate'],
      orderBy: 'scanned_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = _pendingFromRow(rows.first);
    return row.countsAsLocalAcceptance ? row : null;
  }

  Future<PendingCheckIn?> checkInById(String clientEventId) async {
    final db = await database;
    final rows = await db.query(
      'pending_check_ins',
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
    if (rows.isEmpty) return null;
    return _pendingFromRow(rows.first);
  }

  Future<void> markCheckIn(
    String clientEventId, {
    required bool synced,
    required String serverResult,
  }) async {
    final db = await database;
    await db.update(
      'pending_check_ins',
      {'synced': synced ? 1 : 0, 'server_result': serverResult},
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  PendingCheckIn _pendingFromRow(Map<String, Object?> row) {
    return PendingCheckIn(
      clientEventId: row['client_event_id'] as String,
      bookingId: row['booking_id'] as String,
      operatorId: row['operator_id'] as String,
      busId: row['bus_id'] as String,
      travelDate: row['travel_date'] as String,
      deviceId: row['device_id'] as String,
      scannedAt: DateTime.parse(row['scanned_at'] as String),
      ticketRev: (row['ticket_rev'] as num).toInt(),
      reference: row['reference'] as String?,
      synced: (row['synced'] as num) == 1,
      serverResult: row['server_result'] as String?,
    );
  }
}

class _CachePii {
  _CachePii._();
  static final instance = _CachePii._();
  static const _keyName = 'voya_cache_key';
  final _storage = const FlutterSecureStorage();
  enc.Encrypter? _enc;

  Future<enc.Encrypter?> _cipher() async {
    if (_enc != null) return _enc;
    try {
      var raw = await _storage.read(key: _keyName);
      if (raw == null || raw.isEmpty) {
        raw = enc.Key.fromSecureRandom(32).base64;
        await _storage.write(key: _keyName, value: raw);
      }
      _enc = enc.Encrypter(enc.AES(enc.Key.fromBase64(raw)));
      return _enc;
    } catch (_) {
      return null;
    }
  }

  Future<String> protect(String plain) async {
    final cipher = await _cipher();
    if (cipher == null) return _redact(plain);
    final iv = enc.IV.fromSecureRandom(16);
    return '${iv.base64}:${cipher.encrypt(plain, iv: iv).base64}';
  }

  Future<String> reveal(String stored) async {
    if (stored.isEmpty) return '';
    if (!stored.contains(':')) {
      return stored.startsWith('[') || stored.startsWith('{') ? _redact(stored) : stored;
    }
    final cipher = await _cipher();
    if (cipher == null) return '';
    final split = stored.indexOf(':');
    try {
      return cipher.decrypt(
        enc.Encrypted.fromBase64(stored.substring(split + 1)),
        iv: enc.IV.fromBase64(stored.substring(0, split)),
      );
    } catch (_) {
      return '';
    }
  }

  String _redact(String plain) {
    try {
      final decoded = jsonDecode(plain);
      if (decoded is List) {
        return jsonEncode(decoded.map((item) {
          if (item is! Map) return item;
          return {
            'name': item['name'],
            'seatNumber': item['seatNumber'] ?? item['seat_number'],
            'nrc': '',
            'idNumber': '',
          };
        }).toList());
      }
    } catch (_) {}
    return '';
  }

  Future<void> deleteKey() async {
    _enc = null;
    try {
      await _storage.delete(key: _keyName);
    } catch (_) {}
  }
}
