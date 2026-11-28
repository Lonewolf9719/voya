import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:voya/core/ticket_codec.dart';

Uint8List _hex(String hex) {
  final bytes = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return bytes;
}

TicketClaims _claims() {
  return const TicketClaims(
    bookingId: '11111111-1111-4111-8111-111111111111',
    reference: 'AB12CD34',
    operatorId: '22222222-2222-4222-8222-222222222222',
    busId: '33333333-3333-4333-8333-333333333333',
    travelDate: '2026-12-01',
    seats: ['12', '1', '3'],
    ticketRev: 1,
    keyId: 'voya-ed25519-1',
  );
}

void main() {
  const payload =
      '{"v":1,"booking_id":"11111111-1111-4111-8111-111111111111","reference":"AB12CD34","operator_id":"22222222-2222-4222-8222-222222222222","bus_id":"33333333-3333-4333-8333-333333333333","travel_date":"2026-12-01","seats":["1","3","12"],"ticket_rev":1,"key_id":"voya-ed25519-1"}';
  const signature =
      'rGi0Jeps8mP5g23DDW9J9Forh745G9AkncBWabEK9ApixlxNedYYhBjNlEDuLCu6So-I-y66p2LYs5vkKXgsAQ';

  test('canonical payload matches the server byte for byte', () {
    expect(canonicalTicketPayload(_claims()), payload);
  });

  test('the QR round-trips and a pipe string is rejected', () {
    final qr = encodeTicketQr(payload, signature, 'voya-ed25519-1');
    final parsed = parseTicketQr(qr);
    expect(parsed, isNotNull);
    expect(parsed!.payload, payload);
    expect(parsed.claims.seats, ['1', '3', '12']);
    expect(parseTicketQr('VOYA|AB12CD34|Lusaka|Ndola|1,2'), isNull);
    expect(parseTicketQr('AB12CD34'), isNull);
  });

  test('a server Ed25519 signature verifies and a changed seat does not', () async {
    // Public key and signature are from RFC 8032 test vector 1, signed over
    // the canonical payload by the Edge Function tests. Not a production key.
    final publicKey = _hex(
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a',
    );
    final sig = base64Url.decode('$signature==');
    expect(
      await verifyTicketSignature(
        payload: payload,
        signature: sig,
        publicKey: publicKey,
      ),
      isTrue,
    );
    expect(
      await verifyTicketSignature(
        payload: payload.replaceAll('"seats":["1","3","12"]', '"seats":["1","3","13"]'),
        signature: sig,
        publicKey: publicKey,
      ),
      isFalse,
    );
  });

  test('a QR whose JSON was rearranged does not parse', () {
    final rearranged = payload.replaceFirst(
      '{"v":1,"booking_id":',
      '{"booking_id":',
    );
    final qr = encodeTicketQr(
      '${rearranged.substring(0, rearranged.length - 1)},"v":1}',
      signature,
      'voya-ed25519-1',
    );
    expect(parseTicketQr(qr), isNull);
  });
}
