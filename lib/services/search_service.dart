import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/departure.dart';

class SearchService {
  final _sb = Supabase.instance.client;

  /// Calls search_departures() RPC with per-date availability.
  /// Falls back to direct bus_schedules query if the RPC isn't deployed yet.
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

      return rows
          .map((r) => Departure.fromMap(r as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Fallback: direct query (no per-date availability)
      final rows = await _sb
          .from('bus_schedules')
          .select('*, operators(name)')
          .eq('origin', origin)
          .eq('destination', destination)
          .eq('is_active', true)
          .order('departure_time') as List<dynamic>;

      return rows
          .map((r) =>
              Departure.fromSchedule(r as Map<String, dynamic>, travelDate))
          .toList();
    }
  }

  /// Retrieves booked seat labels for a departure (or schedule as fallback).
  Future<List<String>> getBookedSeats({
    String? departureId,
    String? scheduleId,
  }) async {
    try {
      if (departureId != null) {
        final res = await _sb.rpc('departure_booked_seats', params: {
          '_departure_id': departureId,
        }) as List<dynamic>;
        return res.cast<String>();
      } else if (scheduleId != null) {
        final res = await _sb.rpc('booked_seats', params: {
          '_schedule_id': scheduleId,
        }) as List<dynamic>;
        return res.cast<String>();
      }
    } catch (_) {}
    return [];
  }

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
