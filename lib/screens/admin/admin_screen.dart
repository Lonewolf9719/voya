import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';

// ── Providers ────────────────────────────────────────────────────────────────

final allUsersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AuthService().getAllUsers();
});

// ── Screen ───────────────────────────────────────────────────────────────────

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        leading: const BackButton(),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.people_rounded), text: 'Users'),
            Tab(icon: Icon(Icons.info_rounded), text: 'System'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _UsersTab(),
          const _SystemTab(),
        ],
      ),
    );
  }
}

// ── Users tab ──────────────────────────────────────────────────────────────

class _UsersTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersProvider);

    return usersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: VoyaTheme.error),
            const SizedBox(height: 12),
            Text('Could not load users\n$e',
                textAlign: TextAlign.center,
                style: const TextStyle(color: VoyaTheme.textSecondary)),
          ],
        ),
      ),
      data: (users) => ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) => _UserCard(user: users[i]),
      ),
    );
  }
}

class _UserCard extends ConsumerWidget {
  final Map<String, dynamic> user;
  const _UserCard({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = user['role'] as String? ?? 'passenger';
    final name = user['full_name'] as String? ?? 'Unknown';
    final email = user['email'] as String? ?? '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: VoyaTheme.primary.withOpacity(0.1),
              radius: 20,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(
                    color: VoyaTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text(email,
                      style: const TextStyle(
                          fontSize: 12, color: VoyaTheme.textSecondary)),
                ],
              ),
            ),
            PopupMenuButton<String>(
              initialValue: role,
              onSelected: (newRole) async {
                await AuthService().updateUserRole(user['id'] as String, newRole);
                ref.invalidate(allUsersProvider);
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'passenger', child: Text('Passenger')),
                PopupMenuItem(value: 'operator', child: Text('Operator')),
                PopupMenuItem(value: 'admin', child: Text('Admin')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _roleColor(role).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(role,
                        style: TextStyle(
                            fontSize: 12,
                            color: _roleColor(role),
                            fontWeight: FontWeight.w600)),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_drop_down,
                        size: 16, color: _roleColor(role)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin': return const Color(0xFF7C3AED);
      case 'operator': return VoyaTheme.primary;
      default: return VoyaTheme.textSecondary;
    }
  }
}

// ── System tab ─────────────────────────────────────────────────────────────

class _SystemTab extends StatelessWidget {
  const _SystemTab();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _InfoCard(
            title: 'App Info',
            items: const {
              'App Name': 'Voya',
              'Version': '1.0.0',
              'Platform': 'Flutter (Android)',
              'Backend': 'Supabase',
            },
          ),
          const SizedBox(height: 16),
          _InfoCard(
            title: 'Database',
            items: const {
              'Project': 'lonewolf-busbud',
              'Region': 'Africa (Cape Town)',
              'Status': 'Active',
            },
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quick Actions',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  ListTile(
                    leading: const Icon(Icons.refresh_rounded,
                        color: VoyaTheme.primary),
                    title: const Text('Refresh Schema Cache'),
                    onTap: () {},
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_active_rounded,
                        color: VoyaTheme.accent),
                    title: const Text('Send Test Notification'),
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final Map<String, String> items;
  const _InfoCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            ...items.entries.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 100,
                      child: Text(e.key,
                          style: const TextStyle(
                              fontSize: 12,
                              color: VoyaTheme.textSecondary)),
                    ),
                    Expanded(
                      child: Text(e.value,
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
