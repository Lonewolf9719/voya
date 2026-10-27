import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/departure.dart';
import '../services/search_service.dart';

final searchServiceProvider = Provider<SearchService>((ref) => SearchService());

class SearchQuery {
  final String origin;
  final String destination;
  final DateTime travelDate;
  final int passengers;

  const SearchQuery({
    required this.origin,
    required this.destination,
    required this.travelDate,
    this.passengers = 1,
  });
}

final searchQueryProvider = StateProvider<SearchQuery?>((ref) => null);

final searchResultsProvider =
    FutureProvider.autoDispose<List<Departure>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  if (query == null) return [];

  final svc = ref.read(searchServiceProvider);
  await svc.saveSearchHistory(
    origin: query.origin,
    destination: query.destination,
    travelDate: query.travelDate,
  );

  return svc.search(
    origin: query.origin,
    destination: query.destination,
    travelDate: query.travelDate,
  );
});

final bookedSeatsProvider =
    FutureProvider.autoDispose.family<List<String>, Map<String, String?>>((ref, ids) async {
  return ref.read(searchServiceProvider).getBookedSeats(
        departureId: ids['departureId'],
        scheduleId: ids['scheduleId'],
      );
});
