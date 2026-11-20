import 'package:flutter_test/flutter_test.dart';
import 'package:voya/services/assistant_copy.dart';

void main() {
  test('missing API key uses the not-configured message', () {
    final notice = noticeFromBody(status: 503, body: {
      'error':
          "Jarvis isn't set up yet. An administrator needs to add the assistant API key, then try again.",
      'code': 'not_configured',
    });
    expect(notice.code, 'not_configured');
    expect(notice.message, contains('API key'));
  });

  test('rate limit keeps the server message and the remaining count', () {
    final notice = noticeFromBody(status: 429, body: {
      'error': 'You have reached the Jarvis limit for this hour. Please try again later.',
      'code': 'rate_limited',
      'rate_limit': {'limit': 30, 'remaining': 0},
    });
    expect(notice.code, 'rate_limited');
    expect(notice.rateLimit, 30);
    expect(notice.rateRemaining, 0);
  });

  test('a gateway response without JSON still has a Jarvis message', () {
    final notice = noticeFromBody(
      status: 502,
      body: 'Edge Function returned a non-2xx status code',
    );
    expect(notice.code, 'unavailable');
    expect(notice.message, 'Jarvis is unavailable right now. Please try again later.');
  });

  test('an auth failure does not show the raw JWT error', () {
    final notice = noticeFromBody(status: 401, body: {'msg': 'Invalid JWT'});
    expect(notice.code, 'unauthorized');
    expect(notice.message, 'Sign in to use Jarvis.');
  });

  test('an empty reply names Jarvis', () {
    expect(
      jarvisReplyText(message: '  ', hasCards: false),
      'Jarvis does not have a reply for that. Ask about a route, a seat, or a booking.',
    );
    expect(jarvisReplyText(message: '', hasCards: true), 'Here is what Jarvis found.');
  });

  test('booking cards keep seats and drop names, NRCs, and phones', () {
    final card = publicAssistantCard({
      'type': 'booking',
      'reference': 'AB12',
      'status': 'Confirmed',
      'bus_origin': 'Lusaka',
      'bus_destination': 'Ndola',
      'passengers': [
        {
          'name': 'Amina Banda',
          'nrc': '123456/78/1',
          'idNumber': '123456/78/1',
          'phone': '0977000000',
          'seatNumber': '4A',
        },
      ],
      'payment_phone': '0977000000',
    });
    expect(card['seats'], ['4A']);
    expect(card['passenger_count'], 1);
    expect(card.containsKey('passengers'), isFalse);
    expect(card.containsKey('payment_phone'), isFalse);
    expect(card.toString(), isNot(contains('Amina')));
    expect(card.toString(), isNot(contains('123456')));
    expect(card.toString(), isNot(contains('0977')));
  });
}
