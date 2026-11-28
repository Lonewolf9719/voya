import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/boarding_rules.dart';
import '../core/ticket_codec.dart';
import '../core/ticket_keys.dart';
import '../models/boarding.dart';
import 'cache_service.dart';

class BoardPresentation {
  final BoardOutcome outcome;
  final String title;
  final String detail;

  const BoardPresentation({
    required this.outcome,
    required this.title,
    required this.detail,
  });
}

class BoardingService {
  final _sb = Supabase.instance.client;
  final _cache = CacheService.instance;
  static const _deviceKey = 'voya_device_id';

  Future<String> deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    await prefs.setString(_deviceKey, created);
    return created;
  }

  Future<Map<String, Uint8List>> refreshKeys() async {
    try {
      await _sb.functions.invoke('sign-ticket', body: {'action': 'publish_key'});
    } catch (_) {}
    try {
      final rows = await _sb
          .from('ticket_signing_keys')
          .select('key_id, public_key')
          .isFilter('retired_at', null);
      for (final row in rows as List<dynamic>) {
        final map = row as Map<String, dynamic>;
        final keyId = map['key_id'] as String?;
        final publicKey = map['public_key'] as String?;
        if (keyId != null && publicKey != null) {
          await _cache.saveTicketKey(keyId, publicKey);
        }
      }
    } catch (_) {}
    return _cachedKeys();
  }

  Future<Map<String, Uint8List>> _cachedKeys() async {
    final keys = await _cache.ticketKeys();
    for (final entry in builtInTicketPublicKeys.entries) {
      final decoded = decodePublicKey(entry.value);
      if (decoded != null) keys[entry.key] = decoded;
    }
    return keys;
  }

  Future<ManifestSnapshot> downloadManifest({
    required String scheduleId,
    required String travelDate,
  }) async {
    final result = await _sb.rpc('conductor_manifest', params: {
      '_schedule_id': scheduleId,
      '_travel_date': travelDate,
    });
    final map = result is Map<String, dynamic>
        ? result
        : Map<String, dynamic>.from(result as Map);
    final snapshot = ManifestSnapshot.fromMap(map, downloadedAt: DateTime.now());
    await _cache.saveManifest(snapshot);
    return snapshot;
  }

  Future<ManifestSnapshot?> cachedManifest({
    required String scheduleId,
    required String travelDate,
  }) {
    return _cache.getManifest(scheduleId, travelDate);
  }

  Future<List<String>> syncPending() async {
    final pending = await _cache.unsyncedCheckIns();
    if (pending.isEmpty) return [];
    final conflicts = <String>[];
    for (var i = 0; i < pending.length; i += 50) {
      final batch = pending.skip(i).take(50).toList();
      final result = await _sb.rpc('sync_check_ins', params: {
        '_events': batch.map((row) => row.toEvent()).toList(),
      });
      final map = result is Map<String, dynamic>
          ? result
          : Map<String, dynamic>.from(result as Map);
      final rows = map['results'];
      if (rows is! List) continue;
      for (final row in rows) {
        if (row is! Map) continue;
        final id = row['client_event_id'] as String?;
        final outcome = row['result'] as String?;
        if (id == null || outcome == null) continue;
        if (outcome == 'dropped') {
          await _cache.markCheckIn(id, synced: true, serverResult: outcome);
          conflicts.add(outcome);
          continue;
        }
        if (outcome == 'forbidden') {
          await _cache.markCheckIn(id, synced: false, serverResult: outcome);
          continue;
        }
        await _cache.markCheckIn(id, synced: true, serverResult: outcome);
        if (outcome == 'conflict' || outcome == 'rejected_rev' || outcome == 'rejected_wrong_trip') {
          conflicts.add(outcome);
        }
      }
    }
    return conflicts;
  }

  Future<BoardPresentation> boardQr({
    required String raw,
    required bool online,
    required ManifestSnapshot? manifest,
    String? selectedBusId,
    String? selectedTravelDate,
  }) async {
    final parsed = parseTicketQr(raw);
    if (parsed == null) {
      final reference = raw.trim().toUpperCase();
      if (RegExp(r'^[A-F0-9]{8}$').hasMatch(reference)) {
        return boardReference(
          reference: reference,
          online: online,
          manifest: manifest,
          selectedBusId: selectedBusId,
          selectedTravelDate: selectedTravelDate,
        );
      }
      return _show(const BoardDecision(outcome: BoardOutcome.badSignature));
    }

    var keys = await _cachedKeys();
    if (!keys.containsKey(parsed.keyId) && online) {
      keys = await refreshKeys();
    }
    final publicKey = keys[parsed.keyId];
    final signatureOk = publicKey != null &&
        await verifyTicketSignature(
          payload: parsed.payload,
          signature: parsed.signature,
          publicKey: publicKey,
        );
    if (!signatureOk) {
      return _show(const BoardDecision(outcome: BoardOutcome.badSignature));
    }

    if (manifest == null) {
      if (!online) {
        return _show(const BoardDecision(outcome: BoardOutcome.noManifest));
      }
      return _onlineBooking(
        bookingId: parsed.claims.bookingId,
        busId: selectedBusId,
        travelDate: selectedTravelDate,
        operatorId: parsed.claims.operatorId,
        ticketRev: parsed.claims.ticketRev,
        reference: parsed.claims.reference,
      );
    }

    final local = await _cache.localAcceptance(parsed.claims.bookingId);
    final decision = decideBoarding(
      hasManifest: true,
      typedReference: false,
      signatureOk: true,
      payloadOperatorId: parsed.claims.operatorId,
      payloadBusId: parsed.claims.busId,
      payloadTravelDate: parsed.claims.travelDate,
      payloadRev: parsed.claims.ticketRev,
      manifest: manifest,
      entry: manifest.byBookingId(parsed.claims.bookingId),
      locallyAccepted: local != null,
      previousScanAt: local?.scannedAt.toLocal(),
    );
    if (decision.outcome != BoardOutcome.accept) return _show(decision);
    return _queue(
      online: online,
      decision: decision,
      bookingId: parsed.claims.bookingId,
      operatorId: manifest.operatorId,
      busId: manifest.busId,
      travelDate: manifest.travelDate,
      ticketRev: parsed.claims.ticketRev,
      reference: parsed.claims.reference,
    );
  }

  Future<BoardPresentation> boardReference({
    required String reference,
    required bool online,
    required ManifestSnapshot? manifest,
    String? selectedBusId,
    String? selectedTravelDate,
  }) async {
    final normalized = reference.trim().toUpperCase();
    if (manifest == null) {
      if (!online) {
        return _show(const BoardDecision(outcome: BoardOutcome.noManifest));
      }
      return _onlineReference(
        reference: normalized,
        busId: selectedBusId,
        travelDate: selectedTravelDate,
      );
    }
    final entry = manifest.byReference(normalized);
    final local = entry == null ? null : await _cache.localAcceptance(entry.bookingId);
    final decision = decideBoarding(
      hasManifest: true,
      typedReference: true,
      signatureOk: true,
      payloadOperatorId: null,
      payloadBusId: null,
      payloadTravelDate: null,
      payloadRev: null,
      manifest: manifest,
      entry: entry,
      locallyAccepted: local != null,
      previousScanAt: local?.scannedAt.toLocal(),
    );
    if (decision.outcome != BoardOutcome.accept || entry == null) return _show(decision);
    return _queue(
      online: online,
      decision: decision,
      bookingId: entry.bookingId,
      operatorId: manifest.operatorId,
      busId: manifest.busId,
      travelDate: manifest.travelDate,
      ticketRev: entry.ticketRev,
      reference: entry.reference,
    );
  }

  Future<BoardPresentation> _queue({
    required bool online,
    required BoardDecision decision,
    required String bookingId,
    required String operatorId,
    required String busId,
    required String travelDate,
    required int ticketRev,
    required String reference,
  }) async {
    final event = PendingCheckIn(
      clientEventId: const Uuid().v4(),
      bookingId: bookingId,
      operatorId: operatorId,
      busId: busId,
      travelDate: travelDate,
      deviceId: await deviceId(),
      scannedAt: DateTime.now().toUtc(),
      ticketRev: ticketRev,
      reference: reference,
      synced: false,
    );
    await _cache.queueCheckIn(event);
    if (!online) return _show(decision, queuedOffline: true);
    try {
      await syncPending();
      final stored = await _cache.checkInById(event.clientEventId);
      final server = stored?.serverResult;
      if (server == null || server == 'accepted') return _show(decision);
      return _show(_fromServer(server, decision));
    } catch (_) {
      return _show(decision, queuedOffline: true);
    }
  }

  Future<BoardPresentation> _onlineBooking({
    required String bookingId,
    required String? busId,
    required String? travelDate,
    required String operatorId,
    required int ticketRev,
    required String reference,
  }) async {
    try {
      final result = await _sb.rpc('check_in_booking', params: {
        '_booking_id': bookingId,
        if (busId != null) '_bus_id': busId,
        if (travelDate != null) '_travel_date': travelDate,
      });
      final parsed = CheckInResult.fromRpc(result);
      await _rememberOnline(
        bookingId: bookingId,
        operatorId: operatorId,
        busId: busId ?? '',
        travelDate: travelDate ?? '',
        ticketRev: ticketRev,
        reference: reference,
        result: parsed.result,
      );
      return _show(_fromCheckIn(parsed));
    } catch (error) {
      return BoardPresentation(
        outcome: BoardOutcome.conflict,
        title: boardTitle(BoardOutcome.conflict),
        detail: _cleanError(error),
      );
    }
  }

  Future<BoardPresentation> _onlineReference({
    required String reference,
    required String? busId,
    required String? travelDate,
  }) async {
    try {
      final result = await _sb.rpc('check_in_by_reference', params: {
        '_reference': reference,
        if (busId != null) '_bus_id': busId,
        if (travelDate != null) '_travel_date': travelDate,
      });
      final map = result is Map<String, dynamic>
          ? result
          : Map<String, dynamic>.from(result as Map);
      final parsed = CheckInResult.fromRpc(map);
      await _rememberOnline(
        bookingId: '${map['id']}',
        operatorId: '${map['operator_id'] ?? ''}',
        busId: '${map['bus_id'] ?? busId ?? ''}',
        travelDate: '${map['travel_date'] ?? travelDate ?? ''}'.split('T').first,
        ticketRev: (map['ticket_rev'] as num?)?.toInt() ?? 1,
        reference: reference,
        result: parsed.result,
      );
      return _show(_fromCheckIn(parsed));
    } catch (error) {
      return BoardPresentation(
        outcome: BoardOutcome.conflict,
        title: boardTitle(BoardOutcome.conflict),
        detail: _cleanError(error),
      );
    }
  }

  Future<void> _rememberOnline({
    required String bookingId,
    required String operatorId,
    required String busId,
    required String travelDate,
    required int ticketRev,
    required String reference,
    required String result,
  }) async {
    if (bookingId.isEmpty) return;
    final server = result == 'accepted'
        ? 'accepted'
        : result == 'duplicate'
            ? 'duplicate'
            : result;
    await _cache.queueCheckIn(PendingCheckIn(
      clientEventId: const Uuid().v4(),
      bookingId: bookingId,
      operatorId: operatorId,
      busId: busId,
      travelDate: travelDate,
      deviceId: await deviceId(),
      scannedAt: DateTime.now().toUtc(),
      ticketRev: ticketRev,
      reference: reference,
      synced: true,
      serverResult: server,
    ));
  }

  BoardDecision _fromCheckIn(CheckInResult result) {
    if (result.result == 'accepted') {
      return const BoardDecision(outcome: BoardOutcome.accept);
    }
    if (result.result == 'duplicate') {
      return const BoardDecision(outcome: BoardOutcome.duplicate);
    }
    if (result.reason == 'wrong_trip') {
      return const BoardDecision(outcome: BoardOutcome.wrongTrip);
    }
    return const BoardDecision(outcome: BoardOutcome.conflict);
  }

  BoardDecision _fromServer(String result, BoardDecision fallback) {
    switch (result) {
      case 'accepted':
        return fallback;
      case 'duplicate':
        return BoardDecision(
          outcome: BoardOutcome.duplicate,
          passenger: fallback.passenger,
          previousScanAt: fallback.previousScanAt,
        );
      case 'rejected_wrong_trip':
        return BoardDecision(outcome: BoardOutcome.wrongTrip, passenger: fallback.passenger);
      case 'rejected_rev':
        return BoardDecision(outcome: BoardOutcome.rejectedRev, passenger: fallback.passenger);
      default:
        return BoardDecision(outcome: BoardOutcome.conflict, passenger: fallback.passenger);
    }
  }

  BoardPresentation _show(BoardDecision decision, {bool queuedOffline = false}) {
    return BoardPresentation(
      outcome: decision.outcome,
      title: boardTitle(decision.outcome),
      detail: boardDetail(decision, queuedOffline: queuedOffline),
    );
  }

  String _cleanError(Object error) {
    final text = error.toString();
    if (text.contains('Booking not found')) return 'No booking uses that reference.';
    if (text.contains('Forbidden')) return 'You cannot board tickets for this operator.';
    return 'Could not check this ticket in.';
  }
}
