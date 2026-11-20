import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/departure.dart';
import '../../providers/booking_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/voya_empty_state.dart';

class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${query?.origin} → ${query?.destination}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (query != null)
              Text(
                DateFormat('EEE, d MMM').format(query.travelDate),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            onPressed: () {/* filter sheet */},
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: resultsAsync.when(
              loading: () => const _ResultsShimmer(),
              error: (e, _) => VoyaErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(searchResultsProvider),
              ),
              data: (results) {
                if (results.isEmpty) {
                  return VoyaEmptyState(
                    icon: Icons.directions_bus_outlined,
                    title: l10n.noBusesFound,
                    subtitle: l10n.tryDifferentDate,
                    actionLabel: l10n.changeSearch,
                    onAction: () => context.pop(),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (ctx, i) => _BusCard(
                    departure: results[i],
                    passengers: query?.passengers ?? 1,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BusCard extends ConsumerWidget {
  final Departure departure;
  final int passengers;
  const _BusCard({required this.departure, required this.passengers});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final totalPrice = departure.price * passengers;
    final isAvailable = departure.availableSeats >= passengers;

    return Card(
      child: InkWell(
        onTap: isAvailable
            ? () {
                ref.read(selectedDepartureProvider.notifier).state = departure;
                ref.read(passengerCountProvider.notifier).state = passengers;
                ref.read(selectedSeatsProvider.notifier).state = [];
                context.push('/booking');
              }
            : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Operator name + class badge
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: VoyaTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.directions_bus_rounded,
                        color: VoyaTheme.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(departure.operatorName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14)),
                        Text(departure.origin,
                            style: const TextStyle(
                                fontSize: 11, color: VoyaTheme.textSecondary)),
                      ],
                    ),
                  ),
                  _ClassBadge(busClass: departure.busClass),
                ],
              ),
              const SizedBox(height: 16),
              // Time row
              Row(
                children: [
                  _TimeBlock(
                      time: departure.departureTime, city: departure.origin),
                  Expanded(
                    child: Column(
                      children: [
                        const Icon(Icons.arrow_forward,
                            size: 16, color: VoyaTheme.textSecondary),
                        Text(departure.duration,
                            style: const TextStyle(
                                fontSize: 11, color: VoyaTheme.textSecondary)),
                      ],
                    ),
                  ),
                  _TimeBlock(
                      time: departure.arrivalTime,
                      city: departure.destination,
                      rightAlign: true),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              // Price + seats
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'K${totalPrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: VoyaTheme.primary,
                        ),
                      ),
                      if (passengers > 1)
                        Text('K${departure.price} × $passengers pax',
                            style: const TextStyle(
                                fontSize: 11, color: VoyaTheme.textSecondary)),
                    ],
                  ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isAvailable
                            ? l10n.seatsLeft(departure.availableSeats)
                            : l10n.soldOut,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isAvailable
                              ? (departure.availableSeats < 5
                                  ? VoyaTheme.warning
                                  : VoyaTheme.success)
                              : VoyaTheme.error,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (isAvailable)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: VoyaTheme.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(l10n.book,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: VoyaTheme.divider,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(l10n.full,
                              style: const TextStyle(
                                  color: VoyaTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13)),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeBlock extends StatelessWidget {
  final String time;
  final String city;
  final bool rightAlign;
  const _TimeBlock(
      {required this.time, required this.city, this.rightAlign = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          rightAlign ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(time,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold,
                color: VoyaTheme.textPrimary)),
        Text(city,
            style: const TextStyle(
                fontSize: 12, color: VoyaTheme.textSecondary)),
      ],
    );
  }
}

class _ClassBadge extends StatelessWidget {
  final String busClass;
  const _ClassBadge({required this.busClass});

  Color get _color {
    switch (busClass.toLowerCase()) {
      case 'luxury': return const Color(0xFF7C3AED);
      case 'business': return const Color(0xFF1565C0);
      default: return const Color(0xFF047857);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _color.withValues(alpha: 0.3)),
      ),
      child: Text(busClass,
          style: TextStyle(fontSize: 11, color: _color, fontWeight: FontWeight.w600)),
    );
  }
}

class _ResultsShimmer extends StatelessWidget {
  const _ResultsShimmer();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: 180,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
