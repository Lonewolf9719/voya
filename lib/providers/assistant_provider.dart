import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/assistant_service.dart';

class ChatTurn {
  final String role;
  final String text;
  final List<AssistantCard> cards;

  /// Greeting and error copy stay on screen. They are not sent back to Jarvis.
  final bool local;

  const ChatTurn({
    required this.role,
    required this.text,
    this.cards = const [],
    this.local = false,
  });
}

class AssistantState {
  final List<ChatTurn> turns;
  final bool sending;
  final String? notice;
  final String? noticeCode;
  final int? rateLimit;
  final int? rateRemaining;

  const AssistantState({
    required this.turns,
    this.sending = false,
    this.notice,
    this.noticeCode,
    this.rateLimit,
    this.rateRemaining,
  });
}

class AssistantNotifier extends Notifier<AssistantState> {
  @override
  AssistantState build() => const AssistantState(
        turns: [
          ChatTurn(
            role: 'assistant',
            local: true,
            text:
                "I'm Jarvis. I can search buses, check seats, and explain your bookings. I won't take payment — you'll confirm that on the booking screen.",
          ),
        ],
      );

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return;
    final next = [...state.turns, ChatTurn(role: 'user', text: trimmed)];
    state = AssistantState(
      turns: next,
      sending: true,
      rateLimit: state.rateLimit,
      rateRemaining: state.rateRemaining,
    );
    try {
      final reply = await AssistantService().send([
        for (final turn in next)
          if (!turn.local && turn.text.trim().isNotEmpty)
            {'role': turn.role, 'content': turn.text.trim()},
      ]);
      state = AssistantState(
        turns: [
          ...state.turns,
          ChatTurn(role: 'assistant', text: reply.message, cards: reply.cards),
        ],
        rateLimit: reply.rateLimit ?? state.rateLimit,
        rateRemaining: reply.rateRemaining ?? state.rateRemaining,
      );
    } on AssistantException catch (error) {
      state = AssistantState(
        turns: [
          ...state.turns,
          ChatTurn(role: 'assistant', text: error.message, local: true),
        ],
        notice: error.message,
        noticeCode: error.code,
        rateLimit: error.rateLimit ?? state.rateLimit,
        rateRemaining: error.rateRemaining ?? state.rateRemaining,
      );
    }
  }
}

final assistantProvider =
    NotifierProvider<AssistantNotifier, AssistantState>(AssistantNotifier.new);
