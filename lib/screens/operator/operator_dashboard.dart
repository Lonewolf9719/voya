import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/lusaka_time.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/fare_breakdown.dart';
import '../../models/bus_schedule.dart';
import '../../providers/auth_provider.dart';
import '../../providers/booking_provider.dart';
import '../../services/operator_service.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_empty_state.dart';
import '../../widgets/voya_text_field.dart';

// ── Providers ───────────────────────────────────────────────────────────────

final _myOperatorProvider = FutureProvider((ref) async {
  final profile = ref.watch(profileNotifierProvider).valueOrNull;
  if (profile == null) return null;
  return OperatorService().getMyOperator(profile.userId);
});

final operatorStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final profile = ref.watch(profileNotifierProvider).valueOrNull;
  if (profile?.operatorId == null) return {};
  return OperatorService().getOperatorStats(profile!.operatorId!);
});

final operatorSchedulesProvider = FutureProvider<List<BusSchedule>>((ref) async {
  final profile = ref.watch(profileNotifierProvider).valueOrNull;
  if (profile?.operatorId == null) return [];
  return OperatorService().getSchedules(profile!.operatorId!);
});

// ── Dashboard ────────────────────────────────────────────────────────────────

class OperatorDashboard extends ConsumerStatefulWidget {
  const OperatorDashboard({super.key});

  @override
  ConsumerState<OperatorDashboard> createState() => _OperatorDashboardState();
}

class _OperatorDashboardState extends ConsumerState<OperatorDashboard>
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
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final operator = ref.watch(_myOperatorProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Operator Dashboard'),
        leading: const BackButton(),
        actions: [
          IconButton(
            tooltip: 'Board passengers',
            onPressed: () => context.push('/operator/scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_rounded), text: 'Overview'),
            Tab(icon: Icon(Icons.route_rounded), text: 'Schedules'),
            Tab(icon: Icon(Icons.book_rounded), text: 'Bookings'),
          ],
        ),
      ),
      body: profile?.operatorId == null
          ? _NoOperatorState()
          : Column(
              children: [
                if (operator != null && !operator.isActive)
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFFFF7ED),
                    padding: const EdgeInsets.all(12),
                    child: const Text(
                      'Pending approval. Your company is hidden from search until an admin activates it.',
                    ),
                  ),
                Expanded(
                  child: TabBarView(
                    controller: _tabCtrl,
                    children: [
                      _OverviewTab(),
                      _SchedulesTab(),
                      _OperatorBookingsTab(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

// ── No operator linked ───────────────────────────────────────────────────────

class _NoOperatorState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return VoyaEmptyState(
      icon: Icons.directions_bus_outlined,
      title: 'No operator linked',
      subtitle:
          'Register your bus company to access the operator dashboard and start managing routes.',
      actionLabel: 'Register as Operator',
      onAction: () => context.push('/operator/onboarding'),
    );
  }
}

// ── Overview ─────────────────────────────────────────────────────────────────

class _OverviewTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(operatorStatsProvider);

    return statsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => VoyaErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(operatorStatsProvider),
      ),
      data: (stats) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(operatorStatsProvider),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Overview',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _StatCard(
                    label: 'Total Bookings',
                    value: '${stats['totalBookings'] ?? 0}',
                    icon: Icons.confirmation_number_rounded,
                    color: VoyaTheme.primary,
                  ),
                  _StatCard(
                    label: 'Fare volume',
                    value: formatKwacha((stats['fareVolume'] as num?) ?? 0),
                    icon: Icons.payments_rounded,
                    color: VoyaTheme.success,
                  ),
                  _StatCard(
                    label: 'Your payout',
                    value: formatKwacha((stats['operatorPayouts'] as num?) ?? 0),
                    icon: Icons.account_balance_wallet_rounded,
                    color: const Color(0xFF059669),
                  ),
                  _StatCard(
                    label: 'Platform fees',
                    value: formatKwacha((stats['platformFees'] as num?) ?? 0),
                    icon: Icons.percent_rounded,
                    color: const Color(0xFF7C3AED),
                  ),
                  _StatCard(
                    label: 'Confirmed',
                    value: '${stats['confirmedBookings'] ?? 0}',
                    icon: Icons.check_circle_rounded,
                    color: const Color(0xFF0891B2),
                  ),
                  _StatCard(
                    label: 'Active Routes',
                    value: '${stats['activeRoutes'] ?? 0}',
                    icon: Icons.route_rounded,
                    color: VoyaTheme.accent,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              VoyaButton(
                label: 'Board passengers',
                icon: Icons.qr_code_scanner_rounded,
                width: double.infinity,
                onPressed: () => context.push('/operator/scan'),
              ),
              if (ref.watch(profileNotifierProvider).valueOrNull?.isOperator == true) ...[
                const SizedBox(height: 20),
                const _ConductorInvite(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ConductorInvite extends ConsumerStatefulWidget {
  const _ConductorInvite();

  @override
  ConsumerState<_ConductorInvite> createState() => _ConductorInviteState();
}

class _ConductorInviteState extends ConsumerState<_ConductorInvite> {
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final phone = _phone.text.trim();
    if (phone.isEmpty) return;
    setState(() => _saving = true);
    try {
      final result = await OperatorService().inviteConductor(phone);
      _phone.clear();
      if (!mounted) return;
      final name = (result['full_name'] as String?)?.trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            name == null || name.isEmpty
                ? 'Conductor added'
                : '$name can now board passengers',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'), backgroundColor: VoyaTheme.error),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Conductors',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            const Text(
              'Add a crew phone that already has a Voya account. They scan tickets in this app.',
              style: TextStyle(fontSize: 12, color: VoyaTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            VoyaTextField(
              controller: _phone,
              label: 'Phone number',
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            VoyaButton(
              label: 'Make conductor',
              loading: _saving,
              onPressed: _saving ? null : _invite,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _StatCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 24),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: color)),
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: VoyaTheme.textSecondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Schedules ─────────────────────────────────────────────────────────────────

class _SchedulesTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedulesAsync = ref.watch(operatorSchedulesProvider);
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final canManage = profile?.isOperator == true || profile?.isAdmin == true;

    return Scaffold(
      floatingActionButton: !canManage
          ? null
          : FloatingActionButton.extended(
        onPressed: () => _showAddSchedule(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Schedule'),
        backgroundColor: VoyaTheme.primary,
      ),
      body: schedulesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => VoyaErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(operatorSchedulesProvider),
        ),
        data: (schedules) => schedules.isEmpty
            ? const VoyaEmptyState(
                icon: Icons.route_rounded,
                title: 'No routes yet',
                subtitle: 'Tap + to add your first route.',
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(operatorSchedulesProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                  itemCount: schedules.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) => _ScheduleCard(
                    schedule: schedules[i],
                    canManage: canManage,
                  ),
                ),
              ),
      ),
    );
  }

  void _showAddSchedule(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => _AddScheduleSheet(ref: ref),
    );
  }
}

class _ScheduleCard extends ConsumerWidget {
  final BusSchedule schedule;
  final bool canManage;
  const _ScheduleCard({required this.schedule, required this.canManage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${schedule.origin} → ${schedule.destination}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                if (canManage)
                  Switch(
                    value: schedule.isActive,
                    activeThumbColor: VoyaTheme.primary,
                    onChanged: (v) async {
                      try {
                        await OperatorService()
                            .toggleScheduleActive(schedule.id, v);
                        ref.invalidate(operatorSchedulesProvider);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not update schedule: $e')),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.access_time_rounded,
                    size: 14, color: VoyaTheme.textSecondary),
                const SizedBox(width: 4),
                Text('${schedule.departureTime} → ${schedule.arrivalTime}',
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary)),
                const SizedBox(width: 12),
                const Icon(Icons.event_seat_rounded,
                    size: 14, color: VoyaTheme.textSecondary),
                const SizedBox(width: 4),
                Text('${schedule.totalSeats} seats',
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary)),
                const Spacer(),
                Text(schedule.priceFormatted,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, color: VoyaTheme.primary)),
              ],
            ),
            const SizedBox(height: 8),
            _DepartureAlerts(schedule: schedule),
          ],
        ),
      ),
    );
  }
}

class _DepartureAlerts extends StatefulWidget {
  final BusSchedule schedule;
  const _DepartureAlerts({required this.schedule});

  @override
  State<_DepartureAlerts> createState() => _DepartureAlertsState();
}

class _DepartureAlertsState extends State<_DepartureAlerts> {
  String? _notice;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final row = await OperatorService().latestNotice(
        busId: widget.schedule.id,
        travelDate: LusakaTime.isoDate(LusakaTime.dateOnly()),
      );
      if (!mounted || row == null) return;
      setState(() => _notice = _label(row));
    } catch (_) {}
  }

  String _label(Map<String, dynamic> row) {
    if (row['kind'] == 'departed') return 'Marked departed today';
    return 'Delayed ${row['delay_minutes']} min today';
  }

  Future<void> _send(String kind, [int? minutes]) async {
    setState(() => _sending = true);
    try {
      final result = await OperatorService().notifyDeparture(
        busId: widget.schedule.id,
        travelDate: LusakaTime.isoDate(LusakaTime.dateOnly()),
        kind: kind,
        delayMinutes: minutes,
      );
      final sent = result['push_sent'] ?? 0;
      final configured = result['push_configured'] == true;
      if (!mounted) return;
      setState(() => _notice = kind == 'departed'
          ? 'Marked departed today'
          : 'Delayed $minutes min today');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            configured
                ? 'Push sent to $sent device${sent == 1 ? '' : 's'}.'
                : 'Notice saved. Push is not configured yet.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'), backgroundColor: VoyaTheme.error),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              _notice!,
              style: const TextStyle(fontSize: 12, color: VoyaTheme.textSecondary),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(
              label: const Text('Delay 30'),
              onPressed: _sending ? null : () => _send('delay', 30),
            ),
            ActionChip(
              label: const Text('Delay 60'),
              onPressed: _sending ? null : () => _send('delay', 60),
            ),
            ActionChip(
              label: const Text('Departed'),
              onPressed: _sending ? null : () => _send('departed'),
            ),
          ],
        ),
      ],
    );
  }
}

class _AddScheduleSheet extends ConsumerStatefulWidget {
  final WidgetRef ref;
  const _AddScheduleSheet({required this.ref});

  @override
  ConsumerState<_AddScheduleSheet> createState() => _AddScheduleSheetState();
}

class _AddScheduleSheetState extends ConsumerState<_AddScheduleSheet> {
  String? _origin;
  String? _destination;
  final _depTimeCtrl = TextEditingController(text: '08:00');
  final _arrTimeCtrl = TextEditingController(text: '12:00');
  final _priceCtrl = TextEditingController();
  final _seatsCtrl = TextEditingController(text: '44');
  String _busClass = 'economy';
  bool _saving = false;

  @override
  void dispose() {
    _depTimeCtrl.dispose();
    _arrTimeCtrl.dispose();
    _priceCtrl.dispose();
    _seatsCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_origin == null || _destination == null) return;
    if (_priceCtrl.text.isEmpty) return;

    final profile = ref.read(profileNotifierProvider).valueOrNull;
    if (profile?.operatorId == null) return;

    setState(() => _saving = true);
    try {
      await OperatorService().createSchedule(
        origin: _origin!,
        destination: _destination!,
        departureTime: _depTimeCtrl.text,
        arrivalTime: _arrTimeCtrl.text,
        price: int.parse(_priceCtrl.text),
        totalSeats: int.parse(_seatsCtrl.text),
        busClass: _busClass,
      );
      ref.invalidate(operatorSchedulesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add Route Schedule',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _origin,
              hint: const Text('Origin city'),
              items: AppConstants.zambianCities
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _origin = v),
              decoration: const InputDecoration(labelText: 'From'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _destination,
              hint: const Text('Destination city'),
              items: AppConstants.zambianCities
                  .where((c) => c != _origin)
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _destination = v),
              decoration: const InputDecoration(labelText: 'To'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VoyaTextField(
                    controller: _depTimeCtrl,
                    label: 'Departure (HH:mm)',
                    prefixIcon: Icons.departure_board_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VoyaTextField(
                    controller: _arrTimeCtrl,
                    label: 'Arrival (HH:mm)',
                    prefixIcon: Icons.schedule_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: VoyaTextField(
                    controller: _priceCtrl,
                    label: 'Price (ZMW)',
                    prefixIcon: Icons.payments_outlined,
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: VoyaTextField(
                    controller: _seatsCtrl,
                    label: 'Total Seats',
                    prefixIcon: Icons.event_seat_rounded,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _busClass,
              items: const [
                DropdownMenuItem(value: 'economy', child: Text('Economy')),
                DropdownMenuItem(value: 'business', child: Text('Business')),
                DropdownMenuItem(value: 'luxury', child: Text('Luxury')),
              ],
              onChanged: (v) => setState(() => _busClass = v ?? 'economy'),
              decoration: const InputDecoration(labelText: 'Bus Class'),
            ),
            const SizedBox(height: 20),
            VoyaButton(
              label: 'Add Schedule',
              loading: _saving,
              width: double.infinity,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Bookings ──────────────────────────────────────────────────────────────────

class _OperatorBookingsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(operatorBookingFilterProvider);
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final operatorId = profile?.operatorId ?? '';
    final bookingsAsync = ref.watch(operatorBookingsProvider(operatorId));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: filter,
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Status')),
                    DropdownMenuItem(
                        value: 'Confirmed', child: Text('Confirmed')),
                    DropdownMenuItem(
                        value: 'Cancelled', child: Text('Cancelled')),
                    DropdownMenuItem(
                        value: 'Checked-in', child: Text('Checked In')),
                  ],
                  onChanged: (v) =>
                      ref.read(operatorBookingFilterProvider.notifier).state = v,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: bookingsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => VoyaErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(operatorBookingsProvider(operatorId)),
            ),
            data: (bookings) => bookings.isEmpty
                ? const VoyaEmptyState(
                    icon: Icons.inbox_rounded,
                    title: 'No bookings yet',
                    subtitle: 'Bookings on your routes will appear here',
                  )
                : RefreshIndicator(
                    onRefresh: () async =>
                        ref.invalidate(operatorBookingsProvider(operatorId)),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: bookings.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) =>
                          _OperatorBookingCard(booking: bookings[i]),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _OperatorBookingCard extends StatelessWidget {
  final Booking booking;
  const _OperatorBookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('d MMM yyyy')
        .format(booking.travelDate ?? DateTime.now());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(booking.bookingReference,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 1)),
                  Text(
                    '${booking.origin ?? '-'} → ${booking.destination ?? '-'} · $date',
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary),
                  ),
                  Text(
                    '${booking.passengers.length} pax · fare ${formatKwacha(booking.amounts.fareSubtotal)} · payout ${formatKwacha(booking.amounts.operatorPayout)}',
                    style: const TextStyle(
                        fontSize: 12, color: VoyaTheme.textSecondary),
                  ),
                ],
              ),
            ),
            _StatusDot(status: booking.status),
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  final String status;
  const _StatusDot({required this.status});

  Color get _color {
    switch (status) {
      case 'Confirmed':    return VoyaTheme.success;
      case 'Cancelled':    return VoyaTheme.error;
      case 'Checked-in':  return VoyaTheme.primary;
      case 'Completed':   return const Color(0xFF0891B2);
      default:             return VoyaTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 3),
        Text(
          status,
          style: TextStyle(fontSize: 9, color: _color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
