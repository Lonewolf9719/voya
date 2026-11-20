import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../services/booking_service.dart';

class PaymentPendingScreen extends StatefulWidget {
  final Booking booking;
  const PaymentPendingScreen({super.key, required this.booking});

  @override
  State<PaymentPendingScreen> createState() => _PaymentPendingScreenState();
}

class _PaymentPendingScreenState extends State<PaymentPendingScreen> {
  RealtimeChannel? _channel;
  String _status = 'Pending Payment';
  bool _retrying = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _status = widget.booking.status;
    _subscribeToBooking();
    // Polling fallback in case Realtime misses the update
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) => _pollStatus());
  }

  void _subscribeToBooking() {
    _channel = Supabase.instance.client
        .channel('booking-${widget.booking.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'bookings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.booking.id,
          ),
          callback: (payload) {
            final newStatus = payload.newRecord['status'] as String?;
            if (newStatus != null && mounted) {
              setState(() => _status = newStatus);
              if (newStatus == 'Confirmed') _navigateToConfirmation();
            }
          },
        )
        .subscribe();
  }

  Future<void> _pollStatus() async {
    if (!mounted) return;
    try {
      final booking = await BookingService().getBookingById(widget.booking.id);
      if (booking != null && mounted) {
        setState(() => _status = booking.status);
        if (booking.status == 'Confirmed') _navigateToConfirmation(booking: booking);
      }
    } catch (_) {}
  }

  void _navigateToConfirmation({Booking? booking}) {
    _cleanup();
    if (mounted) context.go('/booking/confirmation', extra: booking ?? widget.booking);
  }

  void _cleanup() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_channel != null) {
      Supabase.instance.client.removeChannel(_channel!);
      _channel = null;
    }
  }

  @override
  void dispose() {
    _cleanup();
    super.dispose();
  }

  String _providerLabel(String? provider) {
    switch (provider) {
      case 'mtn_momo':
        return 'MTN Mobile Money';
      case 'airtel_money':
        return 'Airtel Money';
      case 'zamtel_kwacha':
        return 'Zamtel Kwacha';
      default:
        return 'Mobile Money';
    }
  }

  Future<void> _retryPayment() async {
    setState(() {
      _retrying = true;
      _status = 'Pending Payment';
    });
    try {
      await BookingService().initiatePayment(
        bookingId: widget.booking.id,
        amount: widget.booking.totalAmount.toDouble(),
        paymentProvider: widget.booking.paymentProvider ?? 'mtn_momo',
        paymentPhone: widget.booking.paymentPhone ?? '',
      );
      // Re-subscribe to Realtime after retry
      if (_channel != null) {
        await Supabase.instance.client.removeChannel(_channel!);
        _channel = null;
      }
      _subscribeToBooking();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Retry failed: ${e.toString()}'),
            backgroundColor: VoyaTheme.error,
          ),
        );
        setState(() => _status = 'Payment Failed');
      }
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFailed = _status == 'Payment Failed';
    final provider = _providerLabel(widget.booking.paymentProvider);
    final phone = widget.booking.paymentPhone ?? '';

    return Scaffold(
      backgroundColor: VoyaTheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: isFailed
            ? const BackButton()
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cancel',
                onPressed: () async {
                  final leave = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Leave Payment?'),
                      content: const Text(
                        'Your booking is saved. You can complete payment later from My Tickets.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Stay'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Leave'),
                        ),
                      ],
                    ),
                  );
                  if (leave == true && mounted) context.go('/bookings');
                },
              ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 64),

              // Icon
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: (isFailed ? VoyaTheme.error : VoyaTheme.primary)
                      .withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: isFailed
                    ? const Icon(Icons.error_outline_rounded,
                        size: 52, color: VoyaTheme.error)
                    : const _PulsePhoneIcon(),
              ),
              const SizedBox(height: 28),

              // Title
              Text(
                isFailed ? 'Payment Failed' : 'Approve on Your Phone',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Description
              Text(
                isFailed
                    ? 'Your payment could not be completed. You can retry or check your booking in My Tickets.'
                    : 'A prompt has been sent to $phone via $provider.\n\nOpen your phone\'s USSD menu and approve the payment to confirm your seat.',
                style: const TextStyle(
                  fontSize: 14,
                  color: VoyaTheme.textSecondary,
                  height: 1.55,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),

              // Booking reference card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VoyaTheme.divider),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${widget.booking.origin ?? '-'} → ${widget.booking.destination ?? '-'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        _StatusPill(status: _status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.booking.bookingReference,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: VoyaTheme.primary,
                          ),
                        ),
                        Text(
                          'K${widget.booking.totalAmount}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Status indicator
              if (!isFailed)
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Waiting for payment approval…',
                      style: TextStyle(
                        fontSize: 13,
                        color: VoyaTheme.textSecondary,
                      ),
                    ),
                  ],
                ),

              if (isFailed) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _retrying ? null : _retryPayment,
                    child: _retrying
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Retry Payment'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => context.go('/bookings'),
                    child: const Text('View My Tickets'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Pulsing phone icon while waiting
class _PulsePhoneIcon extends StatefulWidget {
  const _PulsePhoneIcon();
  @override
  State<_PulsePhoneIcon> createState() => _PulsePhoneIconState();
}

class _PulsePhoneIconState extends State<_PulsePhoneIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      builder: (_, child) => Transform.scale(scale: _scale.value, child: child),
      child: const Icon(
        Icons.phone_android_rounded,
        size: 50,
        color: VoyaTheme.primary,
      ),
    );
  }
}

// Status pill badge
class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill({required this.status});

  Color get _color {
    switch (status) {
      case 'Confirmed':
        return VoyaTheme.success;
      case 'Payment Failed':
        return VoyaTheme.error;
      default:
        return const Color(0xFFF59E0B); // amber
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status == 'Pending Payment' ? 'Pending' : status,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: _color,
        ),
      ),
    );
  }
}
