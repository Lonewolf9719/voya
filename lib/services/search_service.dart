import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/bus_schedule.dart';
import '../models/departure.dart';
import 'cache_service.dart';

class SearchException implements Exception {
  final String message;
  const SearchException(this.message);
  @override
  String toString() => message;
}

class SearchService {
  final _sb = Supabase.instance.client;
  final _cache = CacheService.instance;

  /// Search for departures.
  /// On success the results are written to the local cache.
  /// On a network failure the local cache is served instead.
  Future<List<Departure>> search({
    required String origin,
    required String destination,
    required DateTime travelDate,
  }) async {
    final dateStr = travelDate.toIso8601String().split('T').first;
    try {
      final rows = await _sb.rpc('search_departures', params: {
        '_origin': origin,
        '_destination': destination,
        '_travel_date': dateStr,
      }) as List<dynamic>;
      final results = rows
          .map((r) => Departure.fromMap(r as Map<String, dynamic>))
          .toList();
      if (results.isNotEmpty) {
        await _cache.cacheSchedules(results.map(_departureToSchedule).toList());
      }
      return results;
    } catch (e) {
      if (await _isOffline()) {
        final cached = await _cache.getCachedSchedules(
          origin: origin,
          destination: destination,
        );
        if (cached.isEmpty) {
          throw const SearchException(
            'You are offline and there are no saved buses for this route.',
          );
        }
        return cached.map((s) => _scheduleToDeparture(s, travelDate)).toList();
      }
      throw SearchException('Could not search buses. $e');
    }
  }

  Future<bool> _isOffline() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.isEmpty ||
          results.every((result) => result == ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  // --- Private helpers ---

  BusSchedule _departureToSchedule(Departure d) => BusSchedule(
        id: d.scheduleId,
        operatorId: d.operatorId,
        operatorName: d.operatorName,
        origin: d.origin,
        destination: d.destination,
        departureTime: d.departureTime,
        arrivalTime: d.arrivalTime,
        duration: d.duration,
        price: d.price,
        busClass: d.busClass,
        totalSeats: d.totalSeats,
        availableSeats: d.availableSeats,
      );

  Departure _scheduleToDeparture(BusSchedule s, DateTime travelDate) =>
      Departure(
        scheduleId: s.id,
        departureId: null,
        operatorId: s.operatorId,
        operatorName: s.operatorName,
        origin: s.origin,
        destination: s.destination,
        departureTime: s.departureTime,
        arrivalTime: s.arrivalTime,
        duration: s.duration,
        price: s.price,
        busClass: s.busClass,
        totalSeats: s.totalSeats,
        availableSeats: s.availableSeats,
        travelDate: travelDate,
      );

  // --- Booked seats ---

  /// Retrieves booked seat labels for a departure (or schedule as fallback).
  Future<List<String>> getBookedSeats({
    String? departureId,
    String? scheduleId,
    DateTime? travelDate,
  }) async {
    if (scheduleId == null || travelDate == null) {
      throw const SearchException('A schedule and travel date are required.');
    }
    final res = await _sb.rpc('booked_seats', params: {
      '_schedule_id': scheduleId,
      '_travel_date': travelDate.toIso8601String().split('T').first,
    }) as List<dynamic>;
    return res.map((seat) => '$seat').toList();
  }

  // --- Search history ---

  Future<void> saveSearchHistory({
    required String origin,
    required String destination,
    required DateTime travelDate,
  }) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('search_history').insert({
        'user_id': uid,
        'origin': origin,
        'destination': destination,
        'travel_date': travelDate.toIso8601String().split('T').first,
      });
    } catch (_) {
      // search_history table may not exist yet — silently skip
    }
  }

  Future<List<Map<String, dynamic>>> getSearchHistory() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return [];
    try {
      final rows = await Supabase.instance.client
          .from('search_history')
          .select()
          .eq('user_id', uid)
          .order('searched_at', ascending: false)
          .limit(10) as List<dynamic>;
      return rows.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
