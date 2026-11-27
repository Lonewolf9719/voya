import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/departure.dart';
import '../../models/fare_breakdown.dart';
import '../../widgets/fare_summary.dart';
import '../../providers/booking_provider.dart';
import '../../services/booking_service.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_empty_state.dart';
import '../../widgets/voya_text_field.dart';

// ── Payment method definitions ─────────────────────────────────────────────

class _PaymentMethod {
  final String id;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool requiresPhone;

  const _PaymentMethod({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.requiresPhone = true,
  });
}

const _kPaymentMethods = [
  _PaymentMethod(
    id: 'mtn_momo',
    label: 'MTN Mobile Money',
    subtitle: 'Pay via MTN MoMo',
    icon: Icons.phone_android_rounded,
    color: Color(0xFFFFCC00),
  ),
  _PaymentMethod(
    id: 'airtel_money',
    label: 'Airtel Money',
    subtitle: 'Pay via Airtel Money',
    icon: Icons.phone_android_rounded,
    color: Color(0xFFE40000),
  ),
  _PaymentMethod(
    id: 'zamtel_kwacha',
    label: 'Zamtel Kwacha',
    subtitle: 'Pay via Zamtel Kwacha',
    icon: Icons.phone_android_rounded,
    color: Color(0xFF00843D),
  ),
  _PaymentMethod(
    id: 'cash',
    label: 'Pay at Station',
    subtitle: 'Cash on arrival — arrive 15 min early',
    icon: Icons.account_balance_wallet_rounded,
    color: Color(0xFF64748B),
    requiresPhone: false,
  ),
];

// ── Main screen ────────────────────────────────────────────────────────────

class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({super.key});

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  int _step = 0; // 0: seat selection, 1: passenger details, 2: review & pay
  bool _submitting = false;

  // Passenger form controllers — one set per passenger
  final List<Map<String, TextEditingController>> _passengerCtrls = [];

  // Payment state
  String _paymentProvider = 'mtn_momo';
  final _paymentPhoneCtrl = TextEditingController();
  FeeSettings? _fees;
  bool _feesLoading = true;
  String? _feesError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final count = ref.read(passengerCountProvider);
      _initPassengerCtrls(count);
    });
    _loadFees();
  }

  Future<void> _loadFees() async {
    setState(() {
      _feesLoading = true;
      _feesError = null;
    });
    try {
      final fees = await BookingService().getFeeSettings();
      if (!mounted) return;
      setState(() {
        _fees = fees;
        _feesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feesLoading = false;
        _feesError = 'Could not load the booking fee. Check your connection and try again.';
      });
    }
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
      for (var c in m.values) {
        c.dispose();
      }
    }
    _paymentPhoneCtrl.dispose();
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
                  selectedPaymentProvider: _paymentProvider,
                  paymentPhoneCtrl: _paymentPhoneCtrl,
                  fees: _fees,
                  feesLoading: _feesLoading,
                  feesError: _feesError,
                  onRetryFees: _loadFees,
                  onPaymentProviderChanged: (id) =>
                      setState(() => _paymentProvider = id),
                ),
              ],
            ),
          ),
          _BottomBar(
            step: _step,
            departure: departure,
            selectedSeats: selectedSeats,
            count: count,
            fees: _fees,
            submitting: _submitting,
            onNext: _handleNext,
            onBack: _handleBack,
            onConfirm: _fees == null ? null : _handleConfirm,
          ),
        ],
      ),
    );
  }

  String get _stepTitle {
    switch (_step) {
      case 0:
        return 'Select Seats';
      case 1:
        return 'Passenger Details';
      default:
        return 'Review & Pay';
    }
  }

  void _handleNext() {
    if (_step == 0) {
      final seats = ref.read(selectedSeatsProvider);
      final count = ref.read(passengerCountProvider);
      if (seats.length < count) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('Please select $count seat${count > 1 ? 's' : ''}')),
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
            SnackBar(
                content: Text('Please enter name for passenger ${i + 1}')),
          );
          break;
        }
        if (_passengerCtrls[i]['nrc']!.text.trim().isEmpty) {
          valid = false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Please enter NRC/ID for passenger ${i + 1}')),
          );
          break;
        }
      }
      if (!valid) return;
    }
    setState(() => _step++);
  }

  void _handleBack() {
    if (_step == 0) {
      context.pop();
    } else {
      setState(() => _step--);
    }
  }

  Future<void> _handleConfirm() async {
    // Validate mobile money phone number
    final method =
        _kPaymentMethods.firstWhere((m) => m.id == _paymentProvider);
    if (_fees == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('The booking fee is still loading. Try again in a moment.')),
      );
      return;
    }

    if (method.requiresPhone && _paymentPhoneCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter your mobile money phone number')),
      );
      return;
    }

    final departure = ref.read(selectedDepartureProvider)!;
    final seats = ref.read(selectedSeatsProvider);

    final passengers = _passengerCtrls.asMap().entries.map((e) {
      final i = e.key;
      final ctrls = e.value;
      return Passenger(
        name: ctrls['name']!.text.trim(),
        nrc: ctrls['nrc']!.text.trim(),
        seatNumber:
            (i < seats.length ? seats[i] : i + 1).toString(),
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
        paymentProvider: _paymentProvider,
        paymentPhone: _paymentPhoneCtrl.text.trim(),
      );
      if (!mounted) return;
      ref.read(myBookingsProvider.notifier).refresh();
      if (!method.requiresPhone) {
        context.go('/booking/confirmation', extra: booking);
        return;
      }
      try {
        await BookingService().initiatePayment(bookingId: booking.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$e'),
              backgroundColor: VoyaTheme.error,
            ),
          );
        }
      }
      if (mounted) context.go('/payment-pending', extra: booking);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Booking failed: $e'),
              backgroundColor: VoyaTheme.error),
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
    final bookedAsync = ref.watch(bookedSeatsProvider(SeatMapQuery(
      scheduleId: departure.scheduleId,
      travelDate: departure.travelDate,
    )));
    final totalSeats = departure.totalSeats;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BookingSummaryCard(departure: departure),
          const SizedBox(height: 20),
          Text('Select $count seat${count > 1 ? 's' : ''}',
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Row(
            children: [
              _SeatLegend(color: VoyaTheme.primary, label: 'Selected'),
              SizedBox(width: 16),
              _SeatLegend(color: VoyaTheme.divider, label: 'Booked'),
              SizedBox(width: 16),
              _SeatLegend(
                  color: Colors.white, label: 'Available', border: true),
            ],
          ),
          const SizedBox(height: 20),
          bookedAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) => VoyaErrorState(
              message: 'Could not load the seat map. $e',
              onRetry: () => ref.invalidate(bookedSeatsProvider(SeatMapQuery(
                scheduleId: departure.scheduleId,
                travelDate: departure.travelDate,
              ))),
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
                  color:
                      isSelected ? Colors.white : VoyaTheme.textPrimary,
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
  const _SeatLegend(
      {required this.color, required this.label, this.border = false});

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
        final seat =
            i < selectedSeats.length ? selectedSeats[i] : i + 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: VoyaTheme.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Passenger ${i + 1} — Seat $seat',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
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

// ── Review & Pay ───────────────────────────────────────────────────────────

class _ReviewStep extends StatelessWidget {
  final Departure departure;
  final List<Map<String, TextEditingController>> controllers;
  final List<int> selectedSeats;
  final String selectedPaymentProvider;
  final TextEditingController paymentPhoneCtrl;
  final FeeSettings? fees;
  final bool feesLoading;
  final String? feesError;
  final VoidCallback onRetryFees;
  final ValueChanged<String> onPaymentProviderChanged;

  const _ReviewStep({
    required this.departure,
    required this.controllers,
    required this.selectedSeats,
    required this.selectedPaymentProvider,
    required this.paymentPhoneCtrl,
    required this.fees,
    required this.feesLoading,
    required this.feesError,
    required this.onRetryFees,
    required this.onPaymentProviderChanged,
  });

  @override
  Widget build(BuildContext context) {
    final quote = fees == null
        ? null
        : FareBreakdown.quote(
            farePerSeat: departure.price,
            passengerCount: controllers.length,
            bookingFeePerSeatZmw: fees!.bookingFeePerSeatZmw,
            operatorCommissionEnabled: fees!.operatorCommissionEnabled,
            operatorCommissionRateFraction: fees!.operatorCommissionRateFraction,
          );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BookingSummaryCard(departure: departure),
          const SizedBox(height: 20),

          // Passenger summary
          const Text('Passengers',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ...controllers.asMap().entries.map((e) {
            final i = e.key;
            final ctrls = e.value;
            final seat =
                i < selectedSeats.length ? selectedSeats[i] : i + 1;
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
                        color:
                            VoyaTheme.primary.withValues(alpha: 0.1),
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
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          Text('NRC: ${ctrls['nrc']!.text}',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: VoyaTheme.textSecondary)),
                        ],
                      ),
                    ),
                    Text('K${departure.price}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 20),

          // Payment method selection
          const Text('Payment Method',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ..._kPaymentMethods.map((method) => _PaymentMethodCard(
                method: method,
                isSelected: selectedPaymentProvider == method.id,
                onTap: () => onPaymentProviderChanged(method.id),
              )),

          // Phone number input (only for mobile money)
          if (_kPaymentMethods
              .firstWhere((m) => m.id == selectedPaymentProvider)
              .requiresPhone) ...[
            const SizedBox(height: 12),
            VoyaTextField(
              controller: paymentPhoneCtrl,
              label: 'Mobile money number (e.g. 097XXXXXXX)',
              prefixIcon: Icons.phone_rounded,
              keyboardType: TextInputType.phone,
            ),
          ],

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: VoyaTheme.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: VoyaTheme.primary.withValues(alpha: 0.2)),
            ),
            child: quote != null
                ? FareSummary(amounts: quote)
                : feesLoading
                    ? const Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Text('Loading the booking fee…'),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(feesError ?? 'The booking fee is unavailable.'),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: onRetryFees,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ── Payment method card ────────────────────────────────────────────────────

class _PaymentMethodCard extends StatelessWidget {
  final _PaymentMethod method;
  final bool isSelected;
  final VoidCallback onTap;

  const _PaymentMethodCard({
    required this.method,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? method.color.withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? method.color : VoyaTheme.divider,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: method.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(method.icon, color: method.color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(method.label,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                  Text(method.subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: VoyaTheme.textSecondary)),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? method.color : Colors.transparent,
                border: Border.all(
                  color: isSelected ? method.color : VoyaTheme.divider,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check_rounded,
                      size: 12, color: Colors.white)
                  : null,
            ),
          ],
        ),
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
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                  ],
                ),
              ),
              Column(
                children: [
                  const Icon(Icons.arrow_forward,
                      color: Colors.white54, size: 18),
                  Text(departure.duration,
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 11)),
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
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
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
  final FeeSettings? fees;
  final bool submitting;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback? onConfirm;

  const _BottomBar({
    required this.step,
    required this.departure,
    required this.selectedSeats,
    required this.count,
    required this.fees,
    required this.submitting,
    required this.onNext,
    required this.onBack,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final quote = fees == null
        ? null
        : FareBreakdown.quote(
            farePerSeat: departure.price,
            passengerCount: count,
            bookingFeePerSeatZmw: fees!.bookingFeePerSeatZmw,
            operatorCommissionEnabled: fees!.operatorCommissionEnabled,
            operatorCommissionRateFraction: fees!.operatorCommissionRateFraction,
          );
    final seats = '$count seat${count > 1 ? 's' : ''}';
    final caption = quote == null || quote.bookingFee == 0
        ? seats
        : '$seats · incl. booking fee';
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: VoyaTheme.divider)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(quote == null ? '…' : formatKwacha(quote.totalAmount),
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: VoyaTheme.primary)),
              Text(caption,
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
