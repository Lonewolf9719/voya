import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/boarding_rules.dart';
import '../../core/lusaka_time.dart';
import '../../core/theme.dart';
import '../../models/boarding.dart';
import '../../models/bus_schedule.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../services/boarding_service.dart';
import '../../services/operator_service.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class ConductorScanScreen extends ConsumerStatefulWidget {
  const ConductorScanScreen({super.key});

  @override
  ConsumerState<ConductorScanScreen> createState() => _ConductorScanScreenState();
}

class _ConductorScanScreenState extends ConsumerState<ConductorScanScreen> {
  final _boarding = BoardingService();
  final _reference = TextEditingController();
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );

  List<BusSchedule> _schedules = [];
  String? _scheduleId;
  late DateTime _travelDate;
  ManifestSnapshot? _manifest;
  bool _loading = true;
  bool _downloading = false;
  bool _busy = false;
  BoardPresentation? _result;

  @override
  void initState() {
    super.initState();
    _travelDate = LusakaTime.dateOnly();
    _load();
  }

  @override
  void dispose() {
    _reference.dispose();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = ref.read(profileNotifierProvider).valueOrNull;
    final operatorId = profile?.operatorId;
    if (operatorId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final schedules = await OperatorService().getSchedules(operatorId);
      await _boarding.refreshKeys();
      final conflicts = await _boarding.syncPending();
      if (!mounted) return;
      setState(() {
        _schedules = schedules.where((row) => row.isActive).toList();
        _scheduleId ??= _schedules.isEmpty ? null : _schedules.first.id;
        _loading = false;
      });
      await _loadCachedManifest();
      if (conflicts.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Some saved boardings need a person to check them.'),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load trips: $error')),
      );
    }
  }

  Future<void> _loadCachedManifest() async {
    final scheduleId = _scheduleId;
    if (scheduleId == null) return;
    final cached = await _boarding.cachedManifest(
      scheduleId: scheduleId,
      travelDate: LusakaTime.isoDate(_travelDate),
    );
    if (mounted) setState(() => _manifest = cached);
  }

  Future<void> _download() async {
    final scheduleId = _scheduleId;
    if (scheduleId == null) return;
    setState(() => _downloading = true);
    try {
      await _boarding.refreshKeys();
      final snapshot = await _boarding.downloadManifest(
        scheduleId: scheduleId,
        travelDate: LusakaTime.isoDate(_travelDate),
      );
      if (mounted) setState(() => _manifest = snapshot);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not download the manifest: $error')),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    String? raw;
    for (final code in capture.barcodes) {
      final value = code.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        raw = value;
        break;
      }
    }
    if (raw == null) return;
    final code = raw;
    await _handle(() => _boarding.boardQr(
          raw: code,
          online: ref.read(isOnlineProvider),
          manifest: _matchingManifest,
          selectedBusId: _scheduleId,
          selectedTravelDate: LusakaTime.isoDate(_travelDate),
        ));
  }

  Future<void> _submitReference() async {
    final reference = _reference.text.trim();
    if (reference.isEmpty) return;
    await _handle(() => _boarding.boardReference(
          reference: reference,
          online: ref.read(isOnlineProvider),
          manifest: _matchingManifest,
          selectedBusId: _scheduleId,
          selectedTravelDate: LusakaTime.isoDate(_travelDate),
        ));
  }

  ManifestSnapshot? get _matchingManifest {
    final manifest = _manifest;
    if (manifest == null || manifest.scheduleId != _scheduleId) return null;
    if (manifest.travelDate != LusakaTime.isoDate(_travelDate)) return null;
    return manifest;
  }

  Future<void> _handle(Future<BoardPresentation> Function() action) async {
    if (_busy || _scheduleId == null) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (mounted) setState(() => _result = result);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isOnlineProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Board passengers'),
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _schedules.isEmpty
              ? const Center(child: Text('No active trips for your operator.'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const OfflineBanner(),
                    DropdownButtonFormField<String>(
                      initialValue: _scheduleId,
                      decoration: const InputDecoration(labelText: 'Trip'),
                      items: _schedules
                          .map((schedule) => DropdownMenuItem(
                                value: schedule.id,
                                child: Text(
                                  '${schedule.origin} → ${schedule.destination} · ${schedule.departureTime}',
                                ),
                              ))
                          .toList(),
                      onChanged: (value) async {
                        setState(() {
                          _scheduleId = value;
                          _result = null;
                        });
                        await _loadCachedManifest();
                      },
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<DateTime>(
                      segments: [
                        ButtonSegment(
                          value: LusakaTime.dateOnly(),
                          label: const Text('Today'),
                        ),
                        ButtonSegment(
                          value: LusakaTime.dateOnly().subtract(const Duration(days: 1)),
                          label: const Text('Yesterday'),
                        ),
                      ],
                      selected: {_travelDate},
                      onSelectionChanged: (value) async {
                        setState(() {
                          _travelDate = value.first;
                          _result = null;
                        });
                        await _loadCachedManifest();
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _manifestLabel(),
                      style: const TextStyle(color: VoyaTheme.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    VoyaButton(
                      label: online ? 'Download manifest' : 'Offline — manifest stays on this phone',
                      loading: _downloading,
                      onPressed: online && !_downloading ? _download : null,
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 240,
                        child: MobileScanner(
                          controller: _scanner,
                          onDetect: _onDetect,
                          errorBuilder: (context, error, child) => const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Camera unavailable. Type the booking reference instead.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_result != null) _ResultPanel(result: _result!),
                    const SizedBox(height: 16),
                    VoyaTextField(
                      controller: _reference,
                      label: 'Booking reference',
                      prefixIcon: Icons.confirmation_number_outlined,
                    ),
                    const SizedBox(height: 12),
                    VoyaButton(
                      label: 'Check reference',
                      loading: _busy,
                      onPressed: _busy ? null : _submitReference,
                    ),
                  ],
                ),
    );
  }

  String _manifestLabel() {
    final manifest = _matchingManifest;
    if (manifest == null) {
      return 'No manifest for this trip. Online check-in still works. Download it before you lose signal. A ticket cancelled after download stays valid until you refresh.';
    }
    final time = DateFormat('HH:mm').format(manifest.downloadedAt.toLocal());
    return 'Manifest downloaded at $time. ${manifest.passengers.length} bookings. Refresh before departure.';
  }
}

class _ResultPanel extends StatelessWidget {
  final BoardPresentation result;
  const _ResultPanel({required this.result});

  @override
  Widget build(BuildContext context) {
    final color = switch (result.outcome) {
      BoardOutcome.accept => VoyaTheme.success,
      BoardOutcome.duplicate => VoyaTheme.warning,
      _ => VoyaTheme.error,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result.title,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color),
          ),
          const SizedBox(height: 4),
          Text(result.detail),
        ],
      ),
    );
  }
}
