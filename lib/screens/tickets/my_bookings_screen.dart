import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../providers/booking_provider.dart';
import '../../widgets/offline_banner.dart';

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
    final bookingsAsync = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tickets'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Upcoming'),
            Tab(text: 'Past'),
            Tab(text: 'Cancelled'),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: bookingsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (bookings) {
                final now = DateTime.now();
                final upcoming = bookings
                    .where((b) =>
                        (b.status == 'Confirmed' ||
                            b.status == 'Checked-in' ||
                            b.status == 'Pending Payment') &&
                        (b.travelDate
                                ?.isAfter(
                                    now.subtract(const Duration(hours: 3))) ??
                            false))
                    .toList();
                final past = bookings
                    .where((b) =>
                        (b.status == 'Confirmed' || b.status == 'Checked-in') &&
                        (b.travelDate
                                ?.isBefore(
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
                        emptyMessage: 'No upcoming trips',
                        onRefresh: () =>
                            ref.read(myBookingsProvider.notifier).refresh()),
                    _BookingList(
                        bookings: past,
                        emptyMessage: 'No past trips',
                        onRefresh: () =>
                            ref.read(myBookingsProvider.notifier).refresh()),
                    _BookingList(
                        bookings: cancelled,
                        emptyMessage: 'No cancelled bookings',
                        onRefresh: () =>
                            ref.read(myBookingsProvider.notifier).refresh()),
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
  final String emptyMessage;
  final Future<void> Function() onRefresh;

  const _BookingList({
    required this.bookings,
    required this.emptyMessage,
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
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.confirmation_num_outlined,
                      size: 72, color: VoyaTheme.divider),
                  const SizedBox(height: 16),
                  Text(emptyMessage,
                      style: const TextStyle(
                          fontSize: 16, color: VoyaTheme.textSecondary)),
                ],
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
                    '${booking.passengers.length} passenger${booking.passengers.length > 1 ? 's' : ''}',
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary),
                  ),
                  const Spacer(),
                  Text(
                    'K${booking.totalAmount.toStringAsFixed(0)}',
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

  String get _label {
    switch (status) {
      case 'Confirmed':
        return 'Confirmed';
      case 'Cancelled':
        return 'Cancelled';
      case 'Checked-in':
        return 'Checked In';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(_label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: _color)),
    );
  }
}
