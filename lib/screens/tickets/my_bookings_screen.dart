import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/booking.dart';
import '../../models/fare_breakdown.dart';
import '../../providers/booking_provider.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/voya_empty_state.dart';

class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bookingsAsync = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myTickets),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: [
            Tab(text: l10n.upcoming),
            Tab(text: l10n.past),
            Tab(text: l10n.cancelled),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: bookingsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => VoyaErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(myBookingsProvider),
              ),
              data: (bookings) {
                final now = DateTime.now();
                final upcoming = bookings
                    .where((b) =>
                        (b.status == 'Confirmed' ||
                            b.status == 'Checked-in' ||
                            b.status == 'Pending Payment') &&
                        (b.travelDate?.isAfter(
                                now.subtract(const Duration(hours: 3))) ??
                            false))
                    .toList();
                final past = bookings
                    .where((b) =>
                        (b.status == 'Confirmed' ||
                            b.status == 'Checked-in') &&
                        (b.travelDate?.isBefore(
                                now.subtract(const Duration(hours: 3))) ??
                            false))
                    .toList();
                final cancelled = bookings
                    .where((b) => b.status == 'Cancelled')
                    .toList();

                return TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _BookingList(
                      bookings: upcoming,
                      emptyIcon: Icons.luggage_rounded,
                      emptyTitle: l10n.noUpcomingTrips,
                      emptySubtitle: l10n.bookBusToStart,
                      emptyActionLabel: l10n.searchRoutes,
                      onEmptyAction: () => context.go('/'),
                      onRefresh: () =>
                          ref.read(myBookingsProvider.notifier).refresh(),
                    ),
                    _BookingList(
                      bookings: past,
                      emptyIcon: Icons.history_rounded,
                      emptyTitle: l10n.noPastTrips,
                      emptySubtitle: l10n.completedTripsHere,
                      onRefresh: () =>
                          ref.read(myBookingsProvider.notifier).refresh(),
                    ),
                    _BookingList(
                      bookings: cancelled,
                      emptyIcon: Icons.cancel_outlined,
                      emptyTitle: l10n.noCancelledBookings,
                      onRefresh: () =>
                          ref.read(myBookingsProvider.notifier).refresh(),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  final List<Booking> bookings;
  final IconData emptyIcon;
  final String emptyTitle;
  final String? emptySubtitle;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final Future<void> Function() onRefresh;

  const _BookingList({
    required this.bookings,
    required this.emptyIcon,
    required this.emptyTitle,
    this.emptySubtitle,
    this.emptyActionLabel,
    this.onEmptyAction,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.5,
              child: VoyaEmptyState(
                icon: emptyIcon,
                title: emptyTitle,
                subtitle: emptySubtitle,
                actionLabel: emptyActionLabel,
                onAction: onEmptyAction,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: bookings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (ctx, i) => _BookingCard(booking: bookings[i]),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final Booking booking;
  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final date = DateFormat('EEE, d MMM yyyy')
        .format(booking.travelDate ?? DateTime.now());
    final isCancelled = booking.status == 'Cancelled';

    return Card(
      child: InkWell(
        onTap: () => context.push('/ticket/${booking.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${booking.origin ?? '-'} → ${booking.destination ?? '-'}',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                  _StatusChip(status: booking.status),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded,
                      size: 14, color: VoyaTheme.textSecondary),
                  const SizedBox(width: 6),
                  Text(date,
                      style: const TextStyle(
                          fontSize: 12, color: VoyaTheme.textSecondary)),
                  const SizedBox(width: 16),
                  const Icon(Icons.schedule_rounded,
                      size: 14, color: VoyaTheme.textSecondary),
                  const SizedBox(width: 6),
                  Text(booking.departureTime ?? '-',
                      style: const TextStyle(
                          fontSize: 12, color: VoyaTheme.textSecondary)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.people_rounded,
                      size: 14, color: VoyaTheme.textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    l10n.passengerCount(booking.passengers.length),
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary),
                  ),
                  const Spacer(),
                  Text(
                    formatKwacha(booking.totalAmount),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isCancelled
                          ? VoyaTheme.textSecondary
                          : VoyaTheme.primary,
                      decoration:
                          isCancelled ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: VoyaTheme.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.confirmation_number_outlined,
                        size: 14, color: VoyaTheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      booking.bookingReference,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: VoyaTheme.primary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  Color get _color {
    switch (status) {
      case 'Confirmed':
        return VoyaTheme.success;
      case 'Cancelled':
        return VoyaTheme.error;
      case 'Checked-in':
        return VoyaTheme.primary;
      default:
        return VoyaTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = switch (status) {
      'Confirmed' => l10n.confirmedStatus,
      'Cancelled' => l10n.cancelledStatus,
      'Checked-in' => l10n.checkedInStatus,
      _ => status,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: _color)),
    );
  }
}
