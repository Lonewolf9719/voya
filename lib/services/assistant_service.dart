import 'package:supabase_flutter/supabase_flutter.dart';

class AssistantException implements Exception {
  final String message;
  const AssistantException(this.message);
  @override
  String toString() => message;
}

class AssistantCard {
  final String type;
  final Map<String, dynamic> data;
  const AssistantCard({required this.type, required this.data});

  factory AssistantCard.fromMap(Map<String, dynamic> map) {
    return AssistantCard(type: map['type'] as String? ?? 'info', data: map);
  }
}

class AssistantReply {
  final String message;
  final List<AssistantCard> cards;
  const AssistantReply({required this.message, required this.cards});
}

class AssistantService {
  Future<AssistantReply> send(List<Map<String, String>> messages) async {
    final response = await Supabase.instance.client.functions.invoke(
      'assistant',
      body: {'messages': messages},
    );
    final data = response.data;
    if (response.status != 200 || data is! Map) {
      final message = data is Map ? data['error']?.toString() : null;
      throw AssistantException(
        message ?? 'The travel assistant is unavailable right now.',
      );
    }
    final cards = (data['cards'] as List? ?? [])
        .whereType<Map>()
        .map((card) => AssistantCard.fromMap(Map<String, dynamic>.from(card)))
        .toList();
    return AssistantReply(
      message: data['message'] as String? ?? '',
      cards: cards,
    );
  }
}
