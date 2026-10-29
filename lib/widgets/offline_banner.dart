import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/connectivity_provider.dart';

/// A thin strip shown at the top of any screen when the device is offline.
/// Renders nothing when online.
///
/// Usage — drop it at the top of any Column/Stack:
///   Column(children: [const OfflineBanner(), ...rest])
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: isOnline
          ? const SizedBox.shrink()
          : Container(
              key: const ValueKey('offline'),
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
              color: Colors.orange.shade700,
              child: const Row(
                children: [
                  Icon(Icons.wifi_off_rounded, color: Colors.white, size: 15),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You\'re offline — showing cached data',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
