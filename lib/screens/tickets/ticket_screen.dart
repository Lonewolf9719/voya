import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../models/fare_breakdown.dart';
import '../../providers/connectivity_provider.dart';
import '../../widgets/fare_summary.dart';
import '../../widgets/offline_banner.dart';
import '../../providers/booking_provider.dart';
import '../../services/booking_service.dart';
import '../../widgets/voya_button.dart';

class TicketScreen extends ConsumerStatefulWidget {
  final String bookingId;
  const TicketScreen({super.key, required this.bookingId});

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  Booking? _booking;
  bool _loading = true;
  bool _cancelling = false;
  bool _generatingPdf = false;

  @override
  void initState() {
    super.initState();
    _loadBooking();
  }

  Future<void> _loadBooking() async {
    try {
      final b = await BookingService().getBookingById(widget.bookingId);
      if (mounted) setState(() { _booking = b; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: const Text(
            'Are you sure you want to cancel this booking? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yes, Cancel',
                  style: TextStyle(color: VoyaTheme.error))),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _cancelling = true);
    try {
      await ref.read(myBookingsProvider.notifier).cancel(widget.bookingId);
      await _loadBooking();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Booking cancelled'),
              backgroundColor: VoyaTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not cancel: $e'),
              backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  void _shareText() {
    if (_booking == null) return;
    final b = _booking!;
    Share.share(
      'My Voya booking:\n'
      '${b.origin} → ${b.destination}\n'
      '${DateFormat('EEE, d MMM yyyy').format(b.travelDate ?? DateTime.now())}'
      ' at ${b.departureTime}\n'
      'Ref: ${b.bookingReference}',
    );
  }

  Future<void> _downloadPdf() async {
    if (_booking == null) return;
    final b = _booking!;

    setState(() => _generatingPdf = true);
    try {
      final doc = pw.Document();
      final dateStr =
          DateFormat('EEEE, d MMMM yyyy').format(b.travelDate ?? DateTime.now());

      final boardingCode = b.boardingCode;
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(36),
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // ── Header ─────────────────────────────────────────────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'VOYA',
                          style: pw.TextStyle(
                            fontSize: 32,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('6B21A8'),
                          ),
                        ),
                        pw.Text(
                          'Intercity Bus Ticket',
                          style: const pw.TextStyle(
                            fontSize: 12,
                            color: PdfColors.grey600,
                          ),
                        ),
                      ],
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(
                            color: PdfColor.fromHex('6B21A8'), width: 1.5),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.center,
                        children: [
                          pw.Text(
                            'BOOKING REF',
                            style: const pw.TextStyle(
                              fontSize: 8,
                              color: PdfColors.grey600,
                              letterSpacing: 1.5,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            b.bookingReference,
                            style: pw.TextStyle(
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromHex('6B21A8'),
                              letterSpacing: 3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (boardingCode != null) ...[
                  pw.SizedBox(height: 16),
                  pw.Center(
                    child: pw.BarcodeWidget(
                      barcode: Barcode.qrCode(),
                      data: boardingCode,
                      width: 140,
                      height: 140,
                    ),
                  ),
                ],
                pw.SizedBox(height: 24),
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: 20),

                // ── Route ──────────────────────────────────────────────
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          b.departureTime ?? '-',
                          style: pw.TextStyle(
                            fontSize: 28,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('6B21A8'),
                          ),
                        ),
                        pw.Text(
                          b.origin ?? '-',
                          style: const pw.TextStyle(
                            fontSize: 14,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ),
                    pw.Text(
                      '→',
                      style: const pw.TextStyle(
                        fontSize: 24,
                        color: PdfColors.grey500,
                      ),
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          b.arrivalTime ?? '-',
                          style: pw.TextStyle(
                            fontSize: 28,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromHex('6B21A8'),
                          ),
                        ),
                        pw.Text(
                          b.destination ?? '-',
                          style: const pw.TextStyle(
                            fontSize: 14,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 20),

                // ── Trip details ───────────────────────────────────────
                pw.Container(
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    children: [
                      _pdfRow('Date', dateStr),
                      pw.SizedBox(height: 8),
                      _pdfRow('Operator', b.operatorName ?? '-'),
                      pw.SizedBox(height: 8),
                      _pdfRow('Status', b.status.toUpperCase()),
                      pw.SizedBox(height: 8),
                      _pdfRow('Passengers', '${b.passengers.length}'),
                    ],
                  ),
                ),
                pw.SizedBox(height: 20),

                // ── Passengers ─────────────────────────────────────────
                pw.Text(
                  'PASSENGERS',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey600,
                    letterSpacing: 1.5,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey300),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(1),
                    1: const pw.FlexColumnWidth(3),
                    2: const pw.FlexColumnWidth(3),
                  },
                  children: [
                    pw.TableRow(
                      decoration:
                          const pw.BoxDecoration(color: PdfColors.grey200),
                      children: [
                        _tableHeader('Seat'),
                        _tableHeader('Full Name'),
                        _tableHeader('NRC / Passport'),
                      ],
                    ),
                    ...b.passengers.map(
                      (p) => pw.TableRow(
                        children: [
                          _tableCell(p.seatNumber),
                          _tableCell(p.name),
                          _tableCell(p.nrc),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 20),

                // ── Total ──────────────────────────────────────────────
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: 12),
                _pdfRow('Fare', formatKwacha(b.amounts.fareSubtotal)),
                pw.SizedBox(height: 6),
                _pdfRow('Booking fee', formatKwacha(b.amounts.bookingFee)),
                pw.SizedBox(height: 6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total',
                      style: const pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      formatKwacha(b.totalAmount),
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('6B21A8'),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 24),

                // ── Footer ─────────────────────────────────────────────
                pw.Divider(color: PdfColors.grey300),
                pw.SizedBox(height: 8),
                pw.Text(
                  'This is an official Voya e-ticket. Present this document or '
                  'your booking reference at boarding. Powered by Voya — '
                  'lonewolfin.com',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey500,
                  ),
                ),
              ],
            );
          },
        ),
      );

      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: 'voya-ticket-${b.bookingReference}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not generate PDF: $e'),
              backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  // PDF helpers
  static pw.Widget _pdfRow(String label, String value) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label,
            style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 11)),
        pw.Text(value,
            style:
                const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
      ],
    );
  }

  static pw.Widget _tableHeader(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: pw.Text(
        text,
        style: const pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _tableCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 10)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ticket')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_booking == null) {
      final online = ref.watch(isOnlineProvider);
      return Scaffold(
        appBar: AppBar(title: const Text('Ticket')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              online
                  ? 'Booking not found'
                  : 'This ticket isn\'t saved on this phone. Open it once while you have a connection.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final b = _booking!;
    final date = DateFormat('EEE, d MMMM yyyy').format(b.travelDate ?? DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ticket'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Share',
            onPressed: _shareText,
          ),
          IconButton(
            icon: _generatingPdf
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'Download PDF',
            onPressed: _generatingPdf ? null : _downloadPdf,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const OfflineBanner(),
            // Status banner
            if (b.status == 'Cancelled')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: VoyaTheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.cancel_outlined, color: VoyaTheme.error),
                    SizedBox(width: 8),
                    Text('This booking has been cancelled',
                        style: TextStyle(
                            color: VoyaTheme.error,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),

            // Route card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.departureTime ?? '-',
                                  style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: VoyaTheme.primary)),
                              Text(b.origin ?? '-',
                                  style: const TextStyle(
                                      color: VoyaTheme.textSecondary)),
                            ],
                          ),
                        ),
                        const Column(
                          children: [
                            Icon(Icons.arrow_forward,
                                color: VoyaTheme.textSecondary),
                          ],
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(b.arrivalTime ?? '-',
                                  style: const TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: VoyaTheme.primary)),
                              Text(b.destination ?? '-',
                                  style: const TextStyle(
                                      color: VoyaTheme.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _InfoRow(label: 'Date', value: date),
                    const SizedBox(height: 8),
                    _InfoRow(label: 'Operator', value: b.operatorName ?? '-'),
                    const SizedBox(height: 8),
                    _InfoRow(
                      label: 'Seats',
                      value: b.passengers.map((p) => p.seatNumber).join(', '),
                    ),
                    const SizedBox(height: 8),
                    _InfoRow(
                      label: 'Status',
                      valueWidget: _StatusBadge(status: b.status),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Passengers
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Passengers',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    ...b.passengers.map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: VoyaTheme.primary
                                      .withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(p.seatNumber,
                                      style: const TextStyle(
                                          color: VoyaTheme.primary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w500)),
                                    Text('NRC: ${p.nrc}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: VoyaTheme.textSecondary)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Payment summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FareSummary(amounts: b.amounts),
              ),
            ),
            const SizedBox(height: 16),

            // Booking reference
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VoyaTheme.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: VoyaTheme.primary.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  const Text('Booking Reference',
                      style: TextStyle(
                          fontSize: 12, color: VoyaTheme.textSecondary)),
                  const SizedBox(height: 6),
                  Text(
                    b.bookingReference,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 3,
                        color: VoyaTheme.primary),
                  ),
                  if (b.boardingCode != null) ...[
                    const SizedBox(height: 16),
                    QrImageView(
                      data: b.boardingCode!,
                      size: 220,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Show this code to the conductor. It stays on this phone after you have opened the ticket online.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: VoyaTheme.textSecondary),
                    ),
                  ] else if (b.status == 'Confirmed' || b.status == 'Checked-in') ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Boarding code is not on this phone yet. Open this ticket once while you are online.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: VoyaTheme.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Download PDF button
            VoyaButton(
              label: 'Download PDF',
              loading: _generatingPdf,
              width: double.infinity,
              icon: Icons.picture_as_pdf_rounded,
              onPressed: _generatingPdf ? null : _downloadPdf,
            ),

            if (b.isCancellable) ...[
              const SizedBox(height: 12),
              VoyaButton(
                label: 'Cancel Booking',
                outlined: true,
                loading: _cancelling,
                color: VoyaTheme.error,
                width: double.infinity,
                onPressed: _cancel,
              ),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? valueWidget;
  const _InfoRow({required this.label, this.value, this.valueWidget});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12, color: VoyaTheme.textSecondary)),
        ),
        valueWidget ??
            Text(value ?? '',
                style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  Color get _color {
    switch (status) {
      case 'confirmed':   return VoyaTheme.success;
      case 'cancelled':   return VoyaTheme.error;
      case 'checked_in':  return VoyaTheme.primary;
      default:            return VoyaTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.bold, color: _color),
      ),
    );
  }
}
