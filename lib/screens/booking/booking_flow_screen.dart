import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/departure.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../services/booking_service.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({super.key});

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  int _step = 0; // 0: seat selection, 1: passenger details, 2: review
  bool _submitting = false;

  // Passenger form controllers — one set per passenger
  final List<Map<String, TextEditingController>> _passengerCtrls = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final count = ref.read(passengerCountProvider);
      _initPassengerCtrls(count);
    });
  }

  void _initPassengerCtrls(int count) {
    _passengerCtrls.clear();
    for (int i = 0; i < count; i++) {
      _passengerCtrls.add({
        'name': TextEditingController(),
        'nrc': TextEditingController(),
        'phone': TextEditingController(),
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    for (final m in _passengerCtrls) {
      m.values.forEach((c) => c.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final departure = ref.watch(selectedDepartureProvider);
    final count = ref.watch(passengerCountProvider);
    final selectedSeats = ref.watch(selectedSeatsProvider);

    if (departure == null) {
      return const Scaffold(body: Center(child: Text('No departure selected')));
    }

    if (_passengerCtrls.length != count) {
      _initPassengerCtrls(count);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_stepTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (_step + 1) / 3,
            backgroundColor: VoyaTheme.divider,
            color: VoyaTheme.primary,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(
              index: _step,
              children: [
                _SeatSelectionStep(
                  departure: departure,
                  selectedSeats: selectedSeats,
                  count: count,
                  onSeatsChanged: (seats) =>
                      ref.read(selectedSeatsProvider.notifier).state = seats,
                ),
                _PassengerDetailsStep(
                  controllers: _passengerCtrls,
                  selectedSeats: selectedSeats,
                ),
                _ReviewStep(
                  departure: departure,
                  controllers: _passengerCtrls,
                  selectedSeats: selectedSeats,
                ),
              ],
            ),
          ),
          _BottomBar(
            step: _step,
            departure: departure,
            selectedSeats: selectedSeats,
            count: count,
            submitting: _submitting,
            onNext: _handleNext,
            onBack: _handleBack,
            onConfirm: _handleConfirm,
          ),
        ],
      ),
    );
  }

  String get _stepTitle {
    switch (_step) {
      case 0: return 'Select Seats';
      case 1: return 'Passenger Details';
      default: return 'Review Booking';
    }
  }

  void _handleNext() {
    if (_step == 0) {
      final seats = ref.read(selectedSeatsProvider);
      final count = ref.read(passengerCountProvider);
      if (seats.length < count) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please select $count seat${count > 1 ? 's' : ''}')),
        );
        return;
      }
    }
    if (_step == 1) {
      bool valid = true;
      for (int i = 0; i < _passengerCtrls.length; i++) {
        if (_passengerCtrls[i]['name']!.text.trim().isEmpty) {
          valid = false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Please enter name for passenger ${i + 1}')),
          );
          break;
        }
        if (_passengerCtrls[i]['nrc']!.text.trim().isEmpty) {
          valid = false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Please enter NRC/ID for passenger ${i + 1}')),
          );
          break;
        }
      }
      if (!valid) return;
    }
    setState(() => _step++);
  }

  void _handleBack() {
    if (_step == 0) context.pop();
    else setState(() => _step--);
  }

  Future<void> _handleConfirm() async {
    final departure = ref.read(selectedDepartureProvider)!;
    final seats = ref.read(selectedSeatsProvider);
    final profile = ref.read(profileNotifierProvider).valueOrNull;

    final passengers = _passengerCtrls.asMap().entries.map((e) {
      final i = e.key;
      final ctrls = e.value;
      return Passenger(
        name: ctrls['name']!.text.trim(),
        nrc: ctrls['nrc']!.text.trim(),
        seatNumber: i < seats.length ? seats[i] : i + 1,
        phone: ctrls['phone']!.text.trim().isNotEmpty
            ? ctrls['phone']!.text.trim()
            : null,
      );
    }).toList();

    setState(() => _submitting = true);
    try {
      final booking = await BookingService().createBooking(
        scheduleId: departure.scheduleId,
        travelDate: departure.travelDate,
        passengers: passengers,
        totalAmount: departure.price * passengers.length,
        paymentMethod: 'cash',
      );
      if (mounted) {
        ref.read(myBookingsProvider.notifier).refresh();
        context.go('/booking/confirmation', extra: booking);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Booking failed: $e'), backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}

// ── Seat Selection ─────────────────────────────────────────────────────────

class _SeatSelectionStep extends ConsumerWidget {
  final Departure departure;
  final List<int> selectedSeats;
  final int count;
  final ValueChanged<List<int>> onSeatsChanged;

  const _SeatSelectionStep({
    required this.departure,
    required this.selectedSeats,
    required this.count,
    required this.onSeatsChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookedAsync = ref.watch(bookedSeatsProvider(departure.scheduleId));
    final totalSeats = departure.totalSeats;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BookingSummaryCard(departure: departure),
          const SizedBox(height: 20),
          Text('Select $count seat${count > 1 ? 's' : ''}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              _SeatLegend(color: VoyaTheme.primary, label: 'Selected'),
              const SizedBox(width: 16),
              _SeatLegend(color: VoyaTheme.divider, label: 'Booked'),
              const SizedBox(width: 16),
              _SeatLegend(color: Colors.white, label: 'Available', border: true),
            ],
          ),
          const SizedBox(height: 20),
          bookedAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => _SeatGrid(
              totalSeats: totalSeats,
              bookedSeats: const [],
              selectedSeats: selectedSeats,
              count: count,
              onChanged: onSeatsChanged,
            ),
            data: (booked) => _SeatGrid(
              totalSeats: totalSeats,
              bookedSeats: booked,
              selectedSeats: selectedSeats,
              count: count,
              onChanged: onSeatsChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatGrid extends StatelessWidget {
  final int totalSeats;
  final List<int> bookedSeats;
  final List<int> selectedSeats;
  final int count;
  final ValueChanged<List<int>> onChanged;

  const _SeatGrid({
    required this.totalSeats,
    required this.bookedSeats,
    required this.selectedSeats,
    required this.count,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.2,
      ),
      itemCount: totalSeats,
      itemBuilder: (ctx, i) {
        final seatNum = i + 1;
        final isBooked = bookedSeats.contains(seatNum);
        final isSelected = selectedSeats.contains(seatNum);

        return GestureDetector(
          onTap: isBooked
              ? null
              : () {
                  final updated = List<int>.from(selectedSeats);
                  if (isSelected) {
                    updated.remove(seatNum);
                  } else if (updated.length < count) {
                    updated.add(seatNum);
                  }
                  onChanged(updated);
                },
          child: Container(
            decoration: BoxDecoration(
              color: isBooked
                  ? VoyaTheme.divider
                  : isSelected
                      ? VoyaTheme.primary
                      : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isBooked
                    ? VoyaTheme.divider
                    : isSelected
                        ? VoyaTheme.primary
                        : VoyaTheme.divider,
              ),
            ),
            child: Center(
              child: Text(
                '$seatNum',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : VoyaTheme.textPrimary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SeatLegend extends StatelessWidget {
  final Color color;
  final String label;
  final bool border;
  const _SeatLegend({required this.color, required this.label, this.border = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: border ? Border.all(color: VoyaTheme.divider) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

// ── Passenger Details ──────────────────────────────────────────────────────

class _PassengerDetailsStep extends StatelessWidget {
  final List<Map<String, TextEditingController>> controllers;
  final List<int> selectedSeats;

  const _PassengerDetailsStep({
    required this.controllers,
    required this.selectedSeats,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: controllers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 20),
      itemBuilder: (ctx, i) {
        final seat = i < selectedSeats.length ? selectedSeats[i] : i + 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: VoyaTheme.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Passenger ${i + 1} — Seat $seat',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            VoyaTextField(
              controller: controllers[i]['name']!,
              label: 'Full name',
              prefixIcon: Icons.person_outline,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            VoyaTextField(
              controller: controllers[i]['nrc']!,
              label: 'NRC / ID number',
              prefixIcon: Icons.badge_outlined,
            ),
            const SizedBox(height: 12),
            VoyaTextField(
              controller: controllers[i]['phone']!,
              label: 'Phone number (optional)',
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
          ],
        );
      },
    );
  }
}

// ── Review ──────────────────────────────────────────────────────────────────

class _ReviewStep extends StatelessWidget {
  final Departure departure;
  final List<Map<String, TextEditingController>> controllers;
  final List<int> selectedSeats;

  const _ReviewStep({
    required this.departure,
    required this.controllers,
    required this.selectedSeats,
  });

  @override
  Widget build(BuildContext context) {
    final total = departure.price * controllers.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BookingSummaryCard(departure: departure),
          const SizedBox(height: 20),
          const Text('Passengers',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ...controllers.asMap().entries.map((e) {
            final i = e.key;
            final ctrls = e.value;
            final seat = i < selectedSeats.length ? selectedSeats[i] : i + 1;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: VoyaTheme.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                          child: Text('$seat',
                              style: const TextStyle(
                                  color: VoyaTheme.primary,
                                  fontWeight: FontWeight.bold))),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ctrls['name']!.text,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('NRC: ${ctrls['nrc']!.text}',
                              style: const TextStyle(
                                  fontSize: 12, color: VoyaTheme.textSecondary)),
                        ],
                      ),
                    ),
                    Text('K${departure.price}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: VoyaTheme.primary.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: VoyaTheme.primary.withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total Amount',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text('K${total.toStringAsFixed(0)}',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: VoyaTheme.primary)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VoyaTheme.warning.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: VoyaTheme.warning, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Payment is collected at the bus station. Please arrive 15 minutes early.',
                    style: TextStyle(
                        fontSize: 12, color: VoyaTheme.warning.withOpacity(0.8)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared summary card ────────────────────────────────────────────────────

class _BookingSummaryCard extends StatelessWidget {
  final Departure departure;
  const _BookingSummaryCard({required this.departure});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [VoyaTheme.primary, VoyaTheme.primaryDark],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(departure.operatorName,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 13)),
              Text(departure.busClass,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(departure.departureTime,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold)),
                    Text(departure.origin,
                        style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
              Column(
                children: [
                  const Icon(Icons.arrow_forward, color: Colors.white54, size: 18),
                  Text(departure.duration,
                      style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ],
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(departure.arrivalTime,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold)),
                    Text(departure.destination,
                        style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Bottom bar ─────────────────────────────────────────────────────────────

class _BottomBar extends StatelessWidget {
  final int step;
  final Departure departure;
  final List<int> selectedSeats;
  final int count;
  final bool submitting;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onConfirm;

  const _BottomBar({
    required this.step,
    required this.departure,
    required this.selectedSeats,
    required this.count,
    required this.submitting,
    required this.onNext,
    required this.onBack,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final total = departure.price * count;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: VoyaTheme.divider)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('K${total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: VoyaTheme.primary)),
              Text('$count seat${count > 1 ? 's' : ''}',
                  style: const TextStyle(
                      fontSize: 12, color: VoyaTheme.textSecondary)),
            ],
          ),
          const SizedBox(width: 12),
          if (step > 0)
            Expanded(
              child: VoyaButton(
                label: 'Back',
                outlined: true,
                onPressed: onBack,
              ),
            ),
          if (step > 0) const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: VoyaButton(
              label: step < 2 ? 'Continue' : 'Confirm Booking',
              loading: submitting,
              onPressed: step < 2 ? onNext : onConfirm,
            ),
          ),
        ],
      ),
    );
  }
}
