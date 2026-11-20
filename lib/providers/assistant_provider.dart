import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/assistant_service.dart';

class ChatTurn {
  final String role;
  final String text;
  final List<AssistantCard> cards;
  const ChatTurn({required this.role, required this.text, this.cards = const []});
}

class AssistantNotifier extends Notifier<List<ChatTurn>> {
  bool sending = false;

  @override
  List<ChatTurn> build() => const [
        ChatTurn(
          role: 'assistant',
          text:
              'I’m Jarvis. I can search buses, check seats, and explain your bookings. I won’t take payment — you’ll confirm that on the booking screen.',
        ),
      ];

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || sending) return;
    sending = true;
    final next = [...state, ChatTurn(role: 'user', text: trimmed)];
    state = next;
    try {
      final reply = await AssistantService().send([
        for (final turn in next)
          if (turn.role == 'user' || turn.text.isNotEmpty)
            {'role': turn.role, 'content': turn.text},
      ]);
      state = [
        ...state,
        ChatTurn(role: 'assistant', text: reply.message, cards: reply.cards),
      ];
    } on AssistantException catch (e) {
      state = [...state, ChatTurn(role: 'assistant', text: e.message)];
    } catch (e) {
      state = [
        ...state,
        ChatTurn(
          role: 'assistant',
          text: 'The travel assistant is unavailable right now. $e',
        ),
      ];
    } finally {
      sending = false;
    }
  }
}

final assistantProvider =
    NotifierProvider<AssistantNotifier, List<ChatTurn>>(AssistantNotifier.new);
