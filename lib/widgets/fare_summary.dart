import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/fare_breakdown.dart';

class FareSummary extends StatelessWidget {
  final FareBreakdown amounts;
  const FareSummary({super.key, required this.amounts});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _line('Fare', formatKwacha(amounts.fareSubtotal)),
        const SizedBox(height: 8),
        _line('Booking fee', formatKwacha(amounts.bookingFee)),
        const SizedBox(height: 8),
        _line(
          'Total',
          formatKwacha(amounts.totalAmount),
          valueStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: VoyaTheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _line(String label, String value, {TextStyle? valueStyle}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        Text(
          value,
          style: valueStyle ?? const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
