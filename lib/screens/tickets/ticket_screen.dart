import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../providers/booking_provider.dart';
import '../../services/booking_service.dart';
import '../../widgets/voya_button.dart';

class TicketScreen extends ConsumerStatefulWidget {
  final String bookingId;
  const TicketScreen({super.key, required this.bookingId});

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  Booking? _booking;
  bool _loading = true;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _loadBooking();
  }

  Future<void> _loadBooking() async {
    try {
      final b = await BookingService().getBookingById(widget.bookingId);
      if (mounted) setState(() { _booking = b; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: const Text(
            'Are you sure you want to cancel this booking? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes, Cancel',
                  style: TextStyle(color: VoyaTheme.error))),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _cancelling = true);
    try {
      await ref.read(myBookingsProvider.notifier).cancel(widget.bookingId);
      await _loadBooking();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Booking cancelled'),
              backgroundColor: VoyaTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not cancel: $e'),
              backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _share() {
    if (_booking == null) return;
    Share.share(
      'My Voya booking:\n'
      '${_booking!.origin} → ${_booking!.destination}\n'
      '${DateFormat('EEE, d MMM yyyy').format(_booking!.travelDate)}'
      ' at ${_booking!.departureTime}\n'
      'Ref: ${_booking!.bookingReference}',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_booking == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ticket')),
        body: const Center(child: Text('Booking not found')),
      );
    }

    final b = _booking!;
    final date = DateFormat('EEE, d MMMM yyyy').format(b.travelDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ticket'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: _share,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Status banner
            if (b.status == 'cancelled')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: VoyaTheme.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.cancel_outlined, color: VoyaTheme.error),
                    SizedBox(width: 8),
                    Text('This booking has been cancelled',
                        style: TextStyle(color: VoyaTheme.error, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            // Route card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.departureTime,
                                  style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: VoyaTheme.primary)),
                              Text(b.origin,
                                  style: const TextStyle(color: VoyaTheme.textSecondary)),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            const Icon(Icons.arrow_forward,
                                color: VoyaTheme.textSecondary),
                          ],
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(b.arrivalTime,
                                  style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: VoyaTheme.primary)),
                              Text(b.destination,
                                  style: const TextStyle(color: VoyaTheme.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _InfoRow(label: 'Date', value: date),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Operator', value: b.operatorName ?? '-'),
                    const SizedBox(height: 8),
                    _InfoRow(
                      label: 'Seats',
                      value: b.passengers.map((p) => '${p.seatNumber}').join(', '),
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      label: 'Status',
                      valueWidget: _StatusBadge(status: b.status),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Passengers
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Passengers',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    ...b.passengers.map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: VoyaTheme.primary.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text('${p.seatNumber}',
                                      style: const TextStyle(
                                          color: VoyaTheme.primary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w500)),
                                    Text('NRC: ${p.nrc}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: VoyaTheme.textSecondary)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Payment summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Amount',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    Text('K${b.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: VoyaTheme.primary)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Reference
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VoyaTheme.primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VoyaTheme.primary.withOpacity(0.2)),
              ),
              child: Column(
                children: [
                  const Text('Booking Reference',
                      style: TextStyle(fontSize: 12, color: VoyaTheme.textSecondary)),
                  const SizedBox(height: 6),
                  Text(
                    b.bookingReference,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 3,
                        color: VoyaTheme.primary),
                  ),
                ],
              ),
            ),
            if (b.isCancellable) ...[
              const SizedBox(height: 24),
              VoyaButton(
                label: 'Cancel Booking',
                outlined: true,
                loading: _cancelling,
                color: VoyaTheme.error,
                width: double.infinity,
                onPressed: _cancel,
              ),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? valueWidget;
  const _InfoRow({required this.label, this.value, this.valueWidget});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12, color: VoyaTheme.textSecondary)),
        ),
        valueWidget ??
            Text(value ?? '',
                style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  Color get _color {
    switch (status) {
      case 'confirmed': return VoyaTheme.success;
      case 'cancelled': return VoyaTheme.error;
      case 'checked_in': return VoyaTheme.primary;
      default: return VoyaTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.bold, color: _color),
      ),
    );
  }
}
