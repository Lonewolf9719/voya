import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/fare_breakdown.dart';
import '../../widgets/voya_button.dart';

class ConfirmationScreen extends StatelessWidget {
  final Booking? booking;
  const ConfirmationScreen({super.key, this.booking});

  @override
  Widget build(BuildContext context) {
    if (booking == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Booking'),
          leading: const BackButton(),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Booking not found'),
              TextButton(
                onPressed: () => context.go('/'),
                child: const Text('Go Home'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: VoyaTheme.primary,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    // Success icon
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_rounded,
                          size: 48, color: Colors.white),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Booking Confirmed!',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Reference: ${booking!.bookingReference}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 32),
                    // Ticket card
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          _TicketHeader(booking: booking!),
                          const _DashedDivider(),
                          _TicketBody(booking: booking!),
                          const _DashedDivider(),
                          _TicketFooter(booking: booking!),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, color: Colors.white70, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              booking!.paymentProvider == null ||
                                  booking!.paymentProvider == 'cash'
                              ? 'Show this ticket at the bus station. Payment is collected on boarding.'
                              : 'Your seat is reserved. Payment via ${_paymentLabel(booking!.paymentProvider)}${booking!.paymentPhone != null && booking!.paymentPhone!.isNotEmpty ? ' to ${booking!.paymentPhone}' : ''}.',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Action buttons
            Padding(
              padding: EdgeInsets.fromLTRB(
                  24, 0, 24, MediaQuery.of(context).padding.bottom + 16),
              child: Column(
                children: [
                  VoyaButton(
                    label: 'View Ticket',
                    width: double.infinity,
                    color: Colors.white,
                    onPressed: () {
                      context.go('/ticket/${booking!.id}');
                    },
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Back to Home',
                        style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketHeader extends StatelessWidget {
  final Booking booking;
  const _TicketHeader({required this.booking});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(booking.departureTime ?? '-',
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: VoyaTheme.primary)),
              Text(booking.origin ?? '-',
                  style: const TextStyle(
                      fontSize: 13, color: VoyaTheme.textSecondary)),
            ],
          ),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Container(height: 1, color: VoyaTheme.divider)),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.directions_bus_rounded,
                          color: VoyaTheme.primary, size: 20),
                    ),
                    Expanded(
                        child: Container(height: 1, color: VoyaTheme.divider)),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(booking.arrivalTime ?? '-',
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: VoyaTheme.primary)),
              Text(booking.destination ?? '-',
                  style: const TextStyle(
                      fontSize: 13, color: VoyaTheme.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TicketBody extends StatelessWidget {
  final Booking booking;
  const _TicketBody({required this.booking});

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('EEE, d MMMM yyyy')
        .format(booking.travelDate ?? DateTime.now());

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _Row(label: 'Date', value: date),
          const SizedBox(height: 10),
          _Row(label: 'Operator', value: booking.operatorName ?? '-'),
          const SizedBox(height: 10),
          _Row(
            label: 'Seats',
            value: booking.passengers.map((p) => p.seatNumber.toString()).join(', '),
          ),
          const SizedBox(height: 10),
          _Row(
            label: 'Passengers',
            value: booking.passengers.map((p) => p.name).join(', '),
          ),
          const SizedBox(height: 10),
          _Row(label: 'Fare', value: formatKwacha(booking.amounts.fareSubtotal)),
          const SizedBox(height: 10),
          _Row(label: 'Booking fee', value: formatKwacha(booking.amounts.bookingFee)),
          const SizedBox(height: 10),
          _Row(
            label: 'Total',
            value: formatKwacha(booking.totalAmount),
            valueStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: VoyaTheme.primary),
          ),
          const SizedBox(height: 10),
          _Row(
            label: 'Payment',
            value: _paymentLabel(booking.paymentProvider),
          ),
          if (booking.paymentPhone != null &&
              booking.paymentPhone!.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Row(label: 'MoMo No.', value: booking.paymentPhone!),
          ],
        ],
      ),
    );
  }
}

class _TicketFooter extends StatelessWidget {
  final Booking booking;
  const _TicketFooter({required this.booking});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reference',
                  style:
                      TextStyle(fontSize: 11, color: VoyaTheme.textSecondary)),
              const SizedBox(height: 2),
              Text(
                booking.bookingReference,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                    color: VoyaTheme.primary),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: VoyaTheme.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              booking.status.toUpperCase(),
              style: const TextStyle(
                  color: VoyaTheme.success,
                  fontWeight: FontWeight.bold,
                  fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final TextStyle? valueStyle;
  const _Row({required this.label, required this.value, this.valueStyle});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12, color: VoyaTheme.textSecondary)),
        ),
        Expanded(
          child: Text(value,
              style: valueStyle ??
                  const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }
}

String _paymentLabel(String? provider) {
  switch (provider) {
    case 'mtn_momo':
      return 'MTN Mobile Money';
    case 'airtel_money':
      return 'Airtel Money';
    case 'zamtel_kwacha':
      return 'Zamtel Kwacha';
    default:
      return 'Pay at Station';
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _halfCircle(right: false),
          Expanded(
            child: LayoutBuilder(builder: (ctx, constraints) {
              final count = (constraints.maxWidth / 8).floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  count,
                  (_) => Container(
                    width: 4,
                    height: 1,
                    color: VoyaTheme.divider,
                  ),
                ),
              );
            }),
          ),
          _halfCircle(right: true),
        ],
      ),
    );
  }

  Widget _halfCircle({required bool right}) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: VoyaTheme.primary,
        borderRadius: BorderRadius.horizontal(
          left: right ? const Radius.circular(16) : Radius.zero,
          right: right ? Radius.zero : const Radius.circular(16),
        ),
      ),
    );
  }
}
