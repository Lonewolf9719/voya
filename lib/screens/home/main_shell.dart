import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../home/search_screen.dart';
import '../tickets/my_bookings_screen.dart';
import '../profile/profile_screen.dart';

final _tabIndexProvider = StateProvider<int>((ref) => 0);

class MainShell extends ConsumerWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final tabIndex = ref.watch(_tabIndexProvider);
    final profileAsync = ref.watch(profileNotifierProvider);

    final bool isOperator = profileAsync.valueOrNull?.isOperator == true;
    final bool isAdmin = profileAsync.valueOrNull?.isAdmin == true;

    final tabs = <Widget>[
      const SearchScreen(),
      const MyBookingsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: tabs[tabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: tabIndex,
        onTap: (i) {
          if (i == 0) {
            ref.read(_tabIndexProvider.notifier).state = 0;
          } else if (i == 1) ref.read(_tabIndexProvider.notifier).state = 1;
          else if (i == 2) ref.read(_tabIndexProvider.notifier).state = 2;
        },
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
      floatingActionButton: (isOperator || isAdmin)
          ? FloatingActionButton.small(
              backgroundColor: VoyaTheme.accent,
              foregroundColor: Colors.white,
              tooltip: isAdmin ? l10n.adminPanel : l10n.operatorDashboard,
              onPressed: () => context.push(isAdmin ? '/admin' : '/operator'),
              child: Icon(isAdmin
                  ? Icons.admin_panel_settings_rounded
                  : Icons.dashboard_rounded),
            )
          : null,
    );
  }
}
