/// User-facing Jarvis copy and payload cleanup.
///
/// Server messages in supabase/functions/assistant/index.ts use the same sentences.
/// These fallbacks cover a gateway response that has no JSON body.
library;

class AssistantNotice {
  final String message;
  final String code;
  final int? rateLimit;
  final int? rateRemaining;

  const AssistantNotice({
    required this.message,
    required this.code,
    this.rateLimit,
    this.rateRemaining,
  });
}

const _droppedCardKeys = {
  'name',
  'nrc',
  'idNumber',
  'id_number',
  'nrcNumber',
  'passport',
  'phone',
  'passenger_name',
  'passenger_phone',
  'passenger_id',
  'payment_phone',
  'passengers',
};

String jarvisMessageForCode(String code) {
  switch (code) {
    case 'not_configured':
      return "Jarvis isn't set up yet. An administrator needs to add the assistant API key, then try again.";
    case 'not_ready':
      return "Jarvis isn't ready yet. Please try again later.";
    case 'rate_limited':
      return 'You have reached the Jarvis limit for this hour. Please try again later.';
    case 'unauthorized':
      return 'Sign in to use Jarvis.';
    case 'not_deployed':
      return "Jarvis isn't available yet. The assistant service has not been deployed.";
    case 'bad_request':
      return 'Send a message to Jarvis.';
    default:
      return 'Jarvis is unavailable right now. Please try again later.';
  }
}

String jarvisReplyText({required String? message, required bool hasCards}) {
  final trimmed = message?.trim() ?? '';
  if (trimmed.isNotEmpty) return trimmed;
  if (hasCards) return 'Here is what Jarvis found.';
  return 'Jarvis does not have a reply for that. Ask about a route, a seat, or a booking.';
}

String codeForStatus(int? status) {
  switch (status) {
    case 400:
    case 405:
      return 'bad_request';
    case 401:
      return 'unauthorized';
    case 404:
      return 'not_deployed';
    case 429:
      return 'rate_limited';
    default:
      return 'unavailable';
  }
}

Map<String, dynamic>? stringKeyMap(Object? body) {
  if (body is! Map) return null;
  return body.map((key, value) => MapEntry(key.toString(), value));
}

(int?, int?) rateLimitFrom(Object? raw) {
  final map = stringKeyMap(raw);
  if (map == null) return (null, null);
  return (_asInt(map['limit']), _asInt(map['remaining']));
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

bool _looksTechnical(String value) {
  final lower = value.toLowerCase();
  return lower.contains('functionexception') ||
      lower.contains('edge function returned') ||
      lower.contains('non-2xx') ||
      lower.contains('jwt') ||
      lower.contains('<html') ||
      lower.contains('internal server error');
}

String? _serverError(Map<String, dynamic> map) {
  for (final key in ['error', 'message', 'msg']) {
    final value = map[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

AssistantNotice noticeFromBody({required int? status, required Object? body}) {
  final map = stringKeyMap(body);
  final rate = rateLimitFrom(map?['rate_limit']);
  final serverCode = map?['code'];
  final code = serverCode is String && serverCode.trim().isNotEmpty
      ? serverCode.trim()
      : codeForStatus(status);
  if (code == 'unauthorized') {
    return AssistantNotice(
      message: jarvisMessageForCode(code),
      code: code,
      rateLimit: rate.$1,
      rateRemaining: rate.$2,
    );
  }
  final serverError = map == null ? null : _serverError(map);
  final message = serverError != null && !_looksTechnical(serverError)
      ? serverError
      : jarvisMessageForCode(code);
  return AssistantNotice(
    message: message,
    code: code,
    rateLimit: rate.$1,
    rateRemaining: rate.$2,
  );
}

/// Drops passenger names, NRC/passport numbers, and phones from a chat card.
/// Seat labels are kept so the booking card still makes sense.
Map<String, dynamic> publicAssistantCard(Map<dynamic, dynamic> raw) {
  final map = <String, dynamic>{};
  raw.forEach((key, value) {
    map[key.toString()] = value;
  });
  if (map['seats'] == null && map['passengers'] is List) {
    final seats = <String>[];
    for (final passenger in map['passengers'] as List) {
      if (passenger is! Map) continue;
      final seat = passenger['seatNumber'] ?? passenger['seat_number'];
      if (seat == null) continue;
      final label = '$seat'.trim();
      if (label.isNotEmpty) seats.add(label);
    }
    map['seats'] = seats;
    map['passenger_count'] ??= (map['passengers'] as List).length;
  }
  map.removeWhere((key, _) => _droppedCardKeys.contains(key));
  return map;
}
