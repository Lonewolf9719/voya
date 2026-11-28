import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';

class MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final isOperator = profile?.isOperator == true;
    final isAdmin = profile?.isAdmin == true;
    final isConductor = profile?.isConductor == true;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (i) => navigationShell.goBranch(
          i,
          initialLocation: i == navigationShell.currentIndex,
        ),
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.search_rounded),
            activeIcon: const Icon(Icons.search_rounded),
            label: l10n.navSearch,
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.confirmation_num_outlined),
            activeIcon: const Icon(Icons.confirmation_num_rounded),
            label: l10n.navTickets,
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_outline_rounded),
            activeIcon: const Icon(Icons.person_rounded),
            label: l10n.navProfile,
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'voya-assistant',
            backgroundColor: VoyaTheme.primary,
            foregroundColor: Colors.white,
            tooltip: 'Jarvis',
            onPressed: () => context.push('/assistant'),
            child: const Icon(Icons.auto_awesome_rounded),
          ),
          if (isConductor) ...[
            const SizedBox(height: 12),
            FloatingActionButton.small(
              heroTag: 'voya-scan',
              backgroundColor: VoyaTheme.accent,
              foregroundColor: Colors.white,
              tooltip: 'Scan tickets',
              onPressed: () => context.push('/operator/scan'),
              child: const Icon(Icons.qr_code_scanner_rounded),
            ),
          ],
          if (isOperator || isAdmin) ...[
            const SizedBox(height: 12),
            FloatingActionButton.small(
              heroTag: 'voya-dashboard',
              backgroundColor: VoyaTheme.accent,
              foregroundColor: Colors.white,
              tooltip: isAdmin ? l10n.adminPanel : l10n.operatorDashboard,
              onPressed: () => context.push(isAdmin ? '/admin' : '/operator'),
              child: Icon(isAdmin
                  ? Icons.admin_panel_settings_rounded
                  : Icons.dashboard_rounded),
            ),
          ],
        ],
      ),
    );
  }
}
