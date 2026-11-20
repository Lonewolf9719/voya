import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'assistant_copy.dart';

class AssistantException implements Exception {
  final String message;
  final String code;
  final int? rateLimit;
  final int? rateRemaining;

  AssistantException(AssistantNotice notice)
      : message = notice.message,
        code = notice.code,
        rateLimit = notice.rateLimit,
        rateRemaining = notice.rateRemaining;

  @override
  String toString() => message;
}

class AssistantCard {
  final String type;
  final Map<String, dynamic> data;
  const AssistantCard({required this.type, required this.data});

  factory AssistantCard.fromMap(Map<String, dynamic> map) {
    final clean = publicAssistantCard(Map<dynamic, dynamic>.from(map));
    return AssistantCard(
      type: clean['type'] as String? ?? 'info',
      data: clean,
    );
  }
}

class AssistantReply {
  final String message;
  final List<AssistantCard> cards;
  final int? rateLimit;
  final int? rateRemaining;

  const AssistantReply({
    required this.message,
    required this.cards,
    this.rateLimit,
    this.rateRemaining,
  });
}

class AssistantService {
  Future<AssistantReply> send(List<Map<String, String>> messages) async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'assistant',
        body: {'messages': messages},
      );
      final status = response.status;
      final data = response.data;
      if (status < 200 || status >= 300) {
        throw AssistantException(noticeFromBody(status: status, body: _body(data)));
      }
      if (data is! Map) {
        throw AssistantException(noticeFromBody(status: status, body: null));
      }
      final map = data.map((key, value) => MapEntry(key.toString(), value));
      if (map['error'] != null && (map['message'] == null || '${map['message']}'.trim().isEmpty)) {
        throw AssistantException(noticeFromBody(status: status, body: map));
      }
      final cards = (map['cards'] as List? ?? [])
          .whereType<Map>()
          .map((card) => AssistantCard.fromMap(Map<String, dynamic>.from(card)))
          .toList();
      final rate = rateLimitFrom(map['rate_limit']);
      return AssistantReply(
        message: jarvisReplyText(
          message: map['message'] as String?,
          hasCards: cards.isNotEmpty,
        ),
        cards: cards,
        rateLimit: rate.$1,
        rateRemaining: rate.$2,
      );
    } on AssistantException {
      rethrow;
    } on FunctionException catch (error) {
      throw AssistantException(
        noticeFromBody(status: error.status, body: _body(error.details)),
      );
    } catch (_) {
      throw AssistantException(noticeFromBody(status: null, body: null));
    }
  }

  Object? _body(Object? data) {
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) return decoded;
        } catch (_) {
          return data;
        }
      }
    }
    return data;
  }
}
