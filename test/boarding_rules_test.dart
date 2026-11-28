import 'package:flutter_test/flutter_test.dart';
import 'package:voya/core/boarding_rules.dart';
import 'package:voya/models/boarding.dart';

ManifestSnapshot _manifest({List<ManifestPassenger>? passengers}) {
  return ManifestSnapshot(
    scheduleId: '33333333-3333-4333-8333-333333333333',
    operatorId: '22222222-2222-4222-8222-222222222222',
    busId: '33333333-3333-4333-8333-333333333333',
    travelDate: '2026-12-01',
    origin: 'Lusaka',
    destination: 'Ndola',
    departureTime: '08:00',
    operatorName: 'Baobab',
    downloadedAt: DateTime.utc(2026, 12, 1, 4, 10),
    passengers: passengers ??
        const [
          ManifestPassenger(
            bookingId: '11111111-1111-4111-8111-111111111111',
            reference: 'AB12CD34',
            seats: ['1', '3'],
            ticketRev: 1,
            status: 'Confirmed',
            displayName: 'Alice Banda',
            nrcLast4: '1234',
          ),
        ],
  );
}

BoardDecision _decide({
  ManifestSnapshot? manifest,
  ManifestPassenger? entry,
  bool typed = false,
  bool signatureOk = true,
  int rev = 1,
  String busId = '33333333-3333-4333-8333-333333333333',
  bool local = false,
  DateTime? previous,
}) {
  final loaded = manifest ?? _manifest();
  return decideBoarding(
    hasManifest: manifest != null || true,
    typedReference: typed,
    signatureOk: signatureOk,
    payloadOperatorId: loaded.operatorId,
    payloadBusId: busId,
    payloadTravelDate: loaded.travelDate,
    payloadRev: rev,
    manifest: loaded,
    entry: entry ?? loaded.passengers.first,
    locallyAccepted: local,
    previousScanAt: previous,
  );
}

void main() {
  test('a matching signed ticket is accepted once', () {
    final decision = _decide();
    expect(decision.outcome, BoardOutcome.accept);
    expect(boardTitle(decision.outcome), 'Boarded');
  });

  test('a second scan on this phone is already boarded', () {
    final when = DateTime(2026, 12, 1, 6, 12);
    final decision = _decide(local: true, previous: when);
    expect(decision.outcome, BoardOutcome.duplicate);
    expect(boardDetail(decision), contains('06:12'));
    expect(boardTitle(decision.outcome), 'Already boarded');
  });

  test('the wrong bus, a bad signature, and a stale revision are refused', () {
    expect(
      _decide(busId: 'other-bus').outcome,
      BoardOutcome.wrongTrip,
    );
    expect(_decide(signatureOk: false).outcome, BoardOutcome.badSignature);
    expect(_decide(rev: 2).outcome, BoardOutcome.rejectedRev);
    expect(
      decideBoarding(
        hasManifest: false,
        typedReference: false,
        signatureOk: true,
        payloadOperatorId: 'op',
        payloadBusId: 'bus',
        payloadTravelDate: '2026-12-01',
        payloadRev: 1,
        manifest: null,
        entry: null,
        locallyAccepted: false,
      ).outcome,
      BoardOutcome.noManifest,
    );
  });

  test('a cancelled manifest row is a conflict and a typed reference can board', () {
    final cancelled = _manifest(passengers: const [
      ManifestPassenger(
        bookingId: '11111111-1111-4111-8111-111111111111',
        reference: 'AB12CD34',
        seats: ['1'],
        ticketRev: 1,
        status: 'Cancelled',
        displayName: 'Alice Banda',
        nrcLast4: '1234',
      ),
    ]);
    expect(
      _decide(manifest: cancelled, entry: cancelled.passengers.first).outcome,
      BoardOutcome.conflict,
    );
    expect(boardTitle(BoardOutcome.conflict), 'Do not board');

    final typed = _decide(typed: true);
    expect(typed.outcome, BoardOutcome.accept);
    expect(
      decideBoarding(
        hasManifest: true,
        typedReference: true,
        signatureOk: true,
        payloadOperatorId: null,
        payloadBusId: null,
        payloadTravelDate: null,
        payloadRev: null,
        manifest: _manifest(passengers: const []),
        entry: null,
        locallyAccepted: false,
      ).outcome,
      BoardOutcome.notOnManifest,
    );
  });

  test('an offline acceptance says it will upload later', () {
    final detail = boardDetail(_decide(), queuedOffline: true);
    expect(detail, contains('back online'));
  });
}
