import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../models/departure.dart';
import '../../providers/assistant_provider.dart';
import '../../providers/booking_provider.dart';
import '../../services/assistant_service.dart';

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

  Future<void> _send() async {
    final text = _controller.text;
    _controller.clear();
    await ref.read(assistantProvider.notifier).send(text);
    if (_scroll.hasClients) {
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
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
    final turns = ref.watch(assistantProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Travel assistant')),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: turns.length,
              itemBuilder: (context, index) {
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
                                : card.type == 'booking'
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
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Ask about a route or a booking',
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(
                    onPressed: _send,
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

class _CardTile extends StatelessWidget {
  final AssistantCard card;
  final VoidCallback? onTap;
  const _CardTile({required this.card, this.onTap});

  @override
  Widget build(BuildContext context) {
    final data = card.data;
    final title = card.type == 'booking'
        ? '${data['bus_origin'] ?? '-'} → ${data['bus_destination'] ?? '-'}'
        : '${data['origin'] ?? '-'} → ${data['destination'] ?? '-'}';
    final subtitle = card.type == 'booking'
        ? '${data['reference'] ?? ''} · ${data['status'] ?? ''}'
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
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(subtitle,
                          style: const TextStyle(
                              fontSize: 12, color: VoyaTheme.textSecondary)),
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
