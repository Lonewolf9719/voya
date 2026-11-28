import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Claims inside a signed ticket. No name, NRC, or phone number.
class TicketClaims {
  final String bookingId;
  final String reference;
  final String operatorId;
  final String busId;
  final String travelDate;
  final List<String> seats;
  final int ticketRev;
  final String keyId;

  const TicketClaims({
    required this.bookingId,
    required this.reference,
    required this.operatorId,
    required this.busId,
    required this.travelDate,
    required this.seats,
    required this.ticketRev,
    required this.keyId,
  });

  static TicketClaims? fromJson(Map<String, dynamic> json) {
    if (json['v'] != 1) return null;
    final bookingId = json['booking_id'];
    final reference = json['reference'];
    final operatorId = json['operator_id'];
    final busId = json['bus_id'];
    final travelDate = json['travel_date'];
    final keyId = json['key_id'];
    final rev = json['ticket_rev'];
    final seatsRaw = json['seats'];
    if (bookingId is! String ||
        reference is! String ||
        operatorId is! String ||
        busId is! String ||
        travelDate is! String ||
        keyId is! String ||
        rev is! int ||
        rev < 1 ||
        seatsRaw is! List) {
      return null;
    }
    final seats = <String>[];
    for (final seat in seatsRaw) {
      if (seat is! String || seat.trim().isEmpty) return null;
      seats.add(seat);
    }
    return TicketClaims(
      bookingId: bookingId,
      reference: reference,
      operatorId: operatorId,
      busId: busId,
      travelDate: travelDate,
      seats: seats,
      ticketRev: rev,
      keyId: keyId,
    );
  }
}

class ParsedTicketQr {
  final String keyId;
  final String payload;
  final Uint8List signature;
  final TicketClaims claims;

  const ParsedTicketQr({
    required this.keyId,
    required this.payload,
    required this.signature,
    required this.claims,
  });
}

int compareTicketSeats(String a, String b) {
  final left = int.tryParse(a);
  final right = int.tryParse(b);
  if (left != null && right != null) return left.compareTo(right);
  return a.compareTo(b);
}

String canonicalTicketPayload(TicketClaims claims) {
  final seats = [...claims.seats]..sort(compareTicketSeats);
  final encodedSeats = seats.map(jsonEncode).join(',');
  return '{"v":1,"booking_id":${jsonEncode(claims.bookingId)},'
      '"reference":${jsonEncode(claims.reference)},'
      '"operator_id":${jsonEncode(claims.operatorId)},'
      '"bus_id":${jsonEncode(claims.busId)},'
      '"travel_date":${jsonEncode(claims.travelDate)},'
      '"seats":[$encodedSeats],'
      '"ticket_rev":${claims.ticketRev},'
      '"key_id":${jsonEncode(claims.keyId)}}';
}

String _padBase64(String value) {
  final remainder = value.length % 4;
  if (remainder == 0) return value;
  return value + ('=' * (4 - remainder));
}

Uint8List _decodeBase64Url(String value) {
  return base64Url.decode(_padBase64(value));
}

String _encodeBase64Url(List<int> bytes) {
  return base64Url.encode(bytes).replaceAll('=', '');
}

String encodeTicketQr(String payload, String signature, String keyId) {
  return 'VOYA1.$keyId.${_encodeBase64Url(utf8.encode(payload))}.$signature';
}

/// Returns null for anything that is not a canonical signed VOYA1 code,
/// including a copied pipe-separated reference.
ParsedTicketQr? parseTicketQr(String raw) {
  final parts = raw.trim().split('.');
  if (parts.length != 4 || parts[0] != 'VOYA1') return null;
  if (!RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(parts[1])) return null;
  try {
    final payload = utf8.decode(_decodeBase64Url(parts[2]));
    final signature = _decodeBase64Url(parts[3]);
    if (signature.length != 64) return null;
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return null;
    final claims = TicketClaims.fromJson(Map<String, dynamic>.from(decoded));
    if (claims == null || claims.keyId != parts[1]) return null;
    if (canonicalTicketPayload(claims) != payload) return null;
    return ParsedTicketQr(
      keyId: parts[1],
      payload: payload,
      signature: signature,
      claims: claims,
    );
  } catch (_) {
    return null;
  }
}

Future<bool> verifyTicketSignature({
  required String payload,
  required Uint8List signature,
  required Uint8List publicKey,
}) async {
  if (publicKey.length != 32 || signature.length != 64) return false;
  try {
    final algorithm = Ed25519();
    final key = SimplePublicKey(publicKey, type: KeyPairType.ed25519);
    final ok = await algorithm.verify(
      utf8.encode(payload),
      signature: Signature(signature, publicKey: key),
    );
    return ok;
  } catch (_) {
    return false;
  }
}

Uint8List? decodePublicKey(String value) {
  try {
    final bytes = _decodeBase64Url(value.trim());
    if (bytes.length != 32) return null;
    return bytes;
  } catch (_) {
    return null;
  }
}
