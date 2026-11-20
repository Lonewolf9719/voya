import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/departure.dart';
import '../../providers/assistant_provider.dart';
import '../../providers/booking_provider.dart';
import '../../services/assistant_service.dart';

const _prompts = [
  'Buses from Lusaka to Ndola tomorrow',
  'Show my bookings',
  'How does mobile money payment work?',
];

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send([String? preset]) async {
    if (ref.read(assistantProvider).sending) return;
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _controller.clear();
    await ref.read(assistantProvider.notifier).send(text);
  }

  void _openDeparture(AssistantCard card) {
    final travel = DateTime.tryParse('${card.data['travel_date']}') ??
        DateTime.now().add(const Duration(days: 1));
    final departure = Departure(
      scheduleId: '${card.data['schedule_id']}',
      operatorId: '${card.data['operator_id'] ?? ''}',
      operatorName: '${card.data['operator_name'] ?? ''}',
      origin: '${card.data['origin'] ?? ''}',
      destination: '${card.data['destination'] ?? ''}',
      departureTime: '${card.data['departure_time'] ?? ''}',
      arrivalTime: '${card.data['arrival_time'] ?? ''}',
      duration: '${card.data['duration'] ?? ''}',
      price: (card.data['price'] as num?)?.toInt() ?? 0,
      busClass: '${card.data['bus_class'] ?? 'Standard'}',
      totalSeats: (card.data['total_seats'] as num?)?.toInt() ?? 0,
      availableSeats: (card.data['available_seats'] as num?)?.toInt() ?? 0,
      travelDate: travel,
    );
    ref.read(selectedDepartureProvider.notifier).state = departure;
    ref.read(passengerCountProvider.notifier).state = 1;
    ref.read(selectedSeatsProvider.notifier).state = [];
    context.push('/booking');
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(assistantProvider);
    ref.listen<AssistantState>(assistantProvider, (previous, next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToEnd();
      });
    });
    final turns = chat.turns;
    final started = turns.any((turn) => turn.role == 'user');
    return Scaffold(
      appBar: AppBar(title: const Text('Jarvis')),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: turns.length + (chat.sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= turns.length) return const _ThinkingBubble();
                final turn = turns[index];
                final mine = turn.role == 'user';
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: mine ? VoyaTheme.primary : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: mine ? null : Border.all(color: VoyaTheme.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          turn.text,
                          style: TextStyle(
                            color: mine ? Colors.white : VoyaTheme.textPrimary,
                          ),
                        ),
                        for (final card in turn.cards)
                          _CardTile(
                            card: card,
                            onTap: card.type == 'departure'
                                ? () => _openDeparture(card)
                                : card.type == 'booking' && card.data['id'] != null
                                    ? () => context.push('/ticket/${card.data['id']}')
                                    : null,
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (!started && !chat.sending)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final prompt in _prompts)
                      ActionChip(
                        label: Text(prompt),
                        onPressed: () => _send(prompt),
                      ),
                  ],
                ),
              ),
            ),
          if (chat.notice != null) _NoticeBanner(chat: chat),
          if (chat.rateRemaining != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${chat.rateRemaining} Jarvis messages left this hour',
                  style: const TextStyle(fontSize: 11, color: VoyaTheme.textSecondary),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !chat.sending,
                      decoration: const InputDecoration(
                        hintText: 'Ask Jarvis about a route or a booking',
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: chat.sending ? null : (_) => _send(),
                    ),
                  ),
                  IconButton(
                    onPressed: chat.sending ? null : () => _send(),
                    tooltip: 'Send to Jarvis',
                    icon: const Icon(Icons.send_rounded),
                    color: VoyaTheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final AssistantState chat;
  const _NoticeBanner({required this.chat});

  @override
  Widget build(BuildContext context) {
    final warn = chat.noticeCode == 'not_configured' ||
        chat.noticeCode == 'not_ready' ||
        chat.noticeCode == 'not_deployed' ||
        chat.noticeCode == 'rate_limited';
    final color = warn ? VoyaTheme.warning : VoyaTheme.error;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        chat.notice ?? '',
        style: TextStyle(color: color, fontSize: 12),
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Text(
          'Jarvis is thinking…',
          style: TextStyle(color: VoyaTheme.textSecondary, fontSize: 13),
        ),
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  final AssistantCard card;
  final VoidCallback? onTap;
  const _CardTile({required this.card, this.onTap});

  @override
  Widget build(BuildContext context) {
    if (card.type == 'stats') return _StatsTile(data: card.data);
    final data = card.data;
    final title = card.type == 'booking'
        ? '${data['bus_origin'] ?? '-'} → ${data['bus_destination'] ?? '-'}'
        : '${data['origin'] ?? '-'} → ${data['destination'] ?? '-'}';
    final seats = _seatLabel(data);
    final subtitle = card.type == 'booking'
        ? '${data['reference'] ?? ''} · ${data['status'] ?? ''}${seats.isEmpty ? '' : ' · $seats'}'
        : '${data['departure_time'] ?? ''} · K${data['price'] ?? 0} · ${data['available_seats'] ?? 0} seats left';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: VoyaTheme.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Icon(Icons.directions_bus_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 12, color: VoyaTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _seatLabel(Map<String, dynamic> data) {
    final raw = data['seats'];
    if (raw is List) {
      final seats = raw.map((seat) => '$seat'.trim()).where((seat) => seat.isNotEmpty).join(', ');
      if (seats.isNotEmpty) return 'Seats $seats';
    }
    final count = data['passenger_count'];
    if (count is num && count > 0) {
      return count == 1 ? '1 passenger' : '$count passengers';
    }
    return '';
  }
}

class _StatsTile extends StatelessWidget {
  final Map<String, dynamic> data;
  const _StatsTile({required this.data});

  static const _labels = {
    'totalUsers': 'Users',
    'totalBookings': 'Bookings',
    'confirmedBookings': 'Confirmed',
    'pendingBookings': 'Pending payment',
    'paymentFailedBookings': 'Payment failed',
    'cancelledBookings': 'Cancelled',
    'completedBookings': 'Completed',
    'activeOperators': 'Active operators',
    'totalOperators': 'Operators',
    'activeRoutes': 'Active routes',
    'totalRevenue': 'Revenue (ZMW)',
  };

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (final entry in _labels.entries)
        if (data[entry.key] != null) '${entry.value}: ${data[entry.key]}',
    ];
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in lines)
            Text(line, style: const TextStyle(fontSize: 12, color: VoyaTheme.textSecondary)),
        ],
      ),
    );
  }
}
