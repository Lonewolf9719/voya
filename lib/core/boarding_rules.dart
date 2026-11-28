import '../models/boarding.dart';

enum BoardOutcome {
  accept,
  duplicate,
  wrongTrip,
  badSignature,
  notOnManifest,
  rejectedRev,
  noManifest,
  conflict,
}

class BoardDecision {
  final BoardOutcome outcome;
  final ManifestPassenger? passenger;
  final DateTime? previousScanAt;

  const BoardDecision({
    required this.outcome,
    this.passenger,
    this.previousScanAt,
  });
}

/// Offline rules. A verified signature is not enough: the loaded manifest is
/// the revocation list. A typed reference skips the signature and uses the
/// same manifest.
BoardDecision decideBoarding({
  required bool hasManifest,
  required bool typedReference,
  required bool signatureOk,
  required String? payloadOperatorId,
  required String? payloadBusId,
  required String? payloadTravelDate,
  required int? payloadRev,
  required ManifestSnapshot? manifest,
  required ManifestPassenger? entry,
  required bool locallyAccepted,
  DateTime? previousScanAt,
}) {
  if (!hasManifest || manifest == null) {
    return const BoardDecision(outcome: BoardOutcome.noManifest);
  }
  if (!typedReference && !signatureOk) {
    return const BoardDecision(outcome: BoardOutcome.badSignature);
  }
  if (!typedReference) {
    if (payloadOperatorId != manifest.operatorId ||
        payloadBusId != manifest.busId ||
        payloadTravelDate != manifest.travelDate) {
      return const BoardDecision(outcome: BoardOutcome.wrongTrip);
    }
  }
  if (entry == null) {
    return const BoardDecision(outcome: BoardOutcome.notOnManifest);
  }
  if (!typedReference && payloadRev != entry.ticketRev) {
    return BoardDecision(outcome: BoardOutcome.rejectedRev, passenger: entry);
  }
  if (locallyAccepted || entry.status == 'Checked-in') {
    return BoardDecision(
      outcome: BoardOutcome.duplicate,
      passenger: entry,
      previousScanAt: previousScanAt,
    );
  }
  if (entry.status != 'Confirmed') {
    return BoardDecision(outcome: BoardOutcome.conflict, passenger: entry);
  }
  return BoardDecision(outcome: BoardOutcome.accept, passenger: entry);
}

String boardTitle(BoardOutcome outcome) {
  switch (outcome) {
    case BoardOutcome.accept:
      return 'Boarded';
    case BoardOutcome.duplicate:
      return 'Already boarded';
    case BoardOutcome.wrongTrip:
    case BoardOutcome.notOnManifest:
      return 'Not on this trip';
    case BoardOutcome.badSignature:
      return 'Signature failed';
    case BoardOutcome.rejectedRev:
      return 'Ticket was reissued';
    case BoardOutcome.noManifest:
      return 'No manifest on this phone';
    case BoardOutcome.conflict:
      return 'Do not board';
  }
}

String boardDetail(BoardDecision decision, {bool queuedOffline = false}) {
  final name = decision.passenger?.displayName;
  final seats = decision.passenger?.seats.join(', ');
  switch (decision.outcome) {
    case BoardOutcome.accept:
      final who = [name, if (seats != null && seats.isNotEmpty) 'seat $seats']
          .whereType<String>()
          .where((part) => part.isNotEmpty)
          .join(', ');
      if (queuedOffline) {
        return '${who.isEmpty ? 'Saved on this phone' : who}. It will upload when you are back online.';
      }
      return who.isEmpty ? 'Checked in.' : who;
    case BoardOutcome.duplicate:
      final when = decision.previousScanAt;
      if (when == null) return 'This ticket was already scanned.';
      final hour = when.hour.toString().padLeft(2, '0');
      final minute = when.minute.toString().padLeft(2, '0');
      return 'Already boarded on this phone at $hour:$minute.';
    case BoardOutcome.badSignature:
      return 'This code is not a Voya ticket.';
    case BoardOutcome.rejectedRev:
      return 'Refresh the manifest before departure.';
    case BoardOutcome.noManifest:
      return 'Download the manifest while you still have a signal.';
    case BoardOutcome.conflict:
      return 'This ticket was cancelled or needs a person to check it.';
    case BoardOutcome.wrongTrip:
    case BoardOutcome.notOnManifest:
      return 'It is not on the manifest for this departure.';
  }
}
