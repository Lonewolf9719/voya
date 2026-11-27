import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../models/fare_breakdown.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/admin_service.dart';
import '../../widgets/voya_empty_state.dart';

// ── Providers ────────────────────────────────────────────────────────────────

final adminStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  return AdminService().getPlatformStats();
});

final allUsersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AuthService().getAllUsers();
});

final allOperatorsAdminProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  return AdminService().getAllOperators();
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
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileNotifierProvider);

    // Guard: non-admins see a locked screen
    final profile = profileAsync.valueOrNull;
    if (profile != null && !profile.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Panel'), leading: const BackButton()),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded,
                  size: 56, color: VoyaTheme.textSecondary.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              const Text('Access restricted',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              const Text('You need admin privileges to view this page.',
                  style: TextStyle(color: VoyaTheme.textSecondary)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        leading: const BackButton(),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_rounded), text: 'Overview'),
            Tab(icon: Icon(Icons.people_rounded), text: 'Users'),
            Tab(icon: Icon(Icons.directions_bus_rounded), text: 'Operators'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _OverviewTab(),
          _UsersTab(),
          _OperatorsTab(),
        ],
      ),
    );
  }
}

// ── Overview tab ─────────────────────────────────────────────────────────────

class _OverviewTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);

    return statsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => VoyaErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(adminStatsProvider),
      ),
      data: (stats) {
        final fare = (stats['fareVolume'] ?? stats['totalRevenue']) as num? ?? 0;
        final platform = (stats['platformFees'] as num?) ?? 0;
        final payout = (stats['operatorPayouts'] as num?) ?? 0;
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminStatsProvider),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Main stats grid ───────────────────────────────────────
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.4,
                  children: [
                    _StatCard(
                      label: 'Total Users',
                      value: '${stats['totalUsers'] ?? 0}',
                      icon: Icons.people_rounded,
                      color: VoyaTheme.primary,
                    ),
                    _StatCard(
                      label: 'Fare volume',
                      value: formatKwacha(fare),
                      icon: Icons.payments_rounded,
                      color: const Color(0xFF059669),
                    ),
                    _StatCard(
                      label: 'Platform fees',
                      value: formatKwacha(platform),
                      icon: Icons.percent_rounded,
                      color: const Color(0xFF7C3AED),
                    ),
                    _StatCard(
                      label: 'Operator payouts',
                      value: formatKwacha(payout),
                      icon: Icons.account_balance_wallet_rounded,
                      color: const Color(0xFF0891B2),
                    ),
                    _StatCard(
                      label: 'Bookings',
                      value: '${stats['totalBookings'] ?? 0}',
                      icon: Icons.confirmation_number_rounded,
                      color: const Color(0xFF0891B2),
                    ),
                    _StatCard(
                      label: 'Active Operators',
                      value: '${stats['activeOperators'] ?? 0} / ${stats['totalOperators'] ?? 0}',
                      icon: Icons.directions_bus_rounded,
                      color: VoyaTheme.accent,
                    ),
                    _StatCard(
                      label: 'Active Routes',
                      value: '${stats['activeRoutes'] ?? 0}',
                      icon: Icons.route_rounded,
                      color: const Color(0xFF7C3AED),
                    ),
                    _StatCard(
                      label: 'Confirmed',
                      value: '${stats['confirmedBookings'] ?? 0}',
                      icon: Icons.check_circle_outline_rounded,
                      color: VoyaTheme.success,
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // ── Booking status breakdown ──────────────────────────────
                const Text('Booking Status',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _StatusRow(
                          label: 'Confirmed',
                          count: (stats['confirmedBookings'] as num?) ?? 0,
                          total: (stats['totalBookings'] as num? ?? 1),
                          color: VoyaTheme.success,
                        ),
                        const SizedBox(height: 10),
                        _StatusRow(
                          label: 'Completed',
                          count: (stats['completedBookings'] as num?) ?? 0,
                          total: (stats['totalBookings'] as num? ?? 1),
                          color: const Color(0xFF0891B2),
                        ),
                        const SizedBox(height: 10),
                        _StatusRow(
                          label: 'Cancelled',
                          count: (stats['cancelledBookings'] as num?) ?? 0,
                          total: (stats['totalBookings'] as num? ?? 1),
                          color: VoyaTheme.error,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ── System info ───────────────────────────────────────────
                const Text('System',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                const Card(
                  child: Column(
                    children: [
                      _InfoRow(label: 'App', value: 'Voya 1.0.0'),
                      Divider(height: 1, indent: 16),
                      _InfoRow(label: 'Backend', value: 'Supabase (Cape Town)'),
                      Divider(height: 1, indent: 16),
                      _InfoRow(label: 'Status', value: '● Live'),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const Spacer(),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: color),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(
                      fontSize: 11, color: VoyaTheme.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String label;
  final num count;
  final num total;
  final Color color;

  const _StatusRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? count / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            const Spacer(),
            Text('$count',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct.toDouble(),
            minHeight: 6,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12, color: VoyaTheme.textSecondary)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ── Users tab ─────────────────────────────────────────────────────────────────

class _UsersTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersProvider);

    return usersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => VoyaErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(allUsersProvider),
      ),
      data: (users) {
        if (users.isEmpty) {
          return const VoyaEmptyState(
            icon: Icons.people_outline_rounded,
            title: 'No users yet',
            subtitle: 'Users will appear here once they sign up.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(allUsersProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) => _UserCard(user: users[i], ref: ref),
          ),
        );
      },
    );
  }
}

class _UserCard extends StatelessWidget {
  final Map<String, dynamic> user;
  final WidgetRef ref;
  const _UserCard({required this.user, required this.ref});

  @override
  Widget build(BuildContext context) {
    final role = user['role'] as String? ?? 'passenger';
    final name = user['full_name'] as String? ?? 'Unknown';
    final email = user['email'] as String? ?? '';
    final phone = user['phone'] as String? ?? '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: _roleColor(role).withValues(alpha: 0.12),
              radius: 20,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: TextStyle(
                    color: _roleColor(role), fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w500, fontSize: 13)),
                  if (email.isNotEmpty)
                    Text(email,
                        style: const TextStyle(
                            fontSize: 11, color: VoyaTheme.textSecondary)),
                  if (phone.isNotEmpty)
                    Text(phone,
                        style: const TextStyle(
                            fontSize: 11, color: VoyaTheme.textSecondary)),
                ],
              ),
            ),
            PopupMenuButton<String>(
              initialValue: role,
              onSelected: (newRole) async {
                try {
                  await AuthService().updateUserRole(
                    user['user_id'] as String,
                    newRole,
                  );
                  ref.invalidate(allUsersProvider);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Could not change role: $e')),
                    );
                  }
                }
              },
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'passenger', child: Text('Passenger')),
                PopupMenuItem(value: 'operator', child: Text('Operator')),
                PopupMenuItem(value: 'admin', child: Text('Admin')),
              ],
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _roleColor(role).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(role,
                        style: TextStyle(
                            fontSize: 11,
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
      case 'admin':    return const Color(0xFF7C3AED);
      case 'operator': return VoyaTheme.primary;
      default:         return VoyaTheme.textSecondary;
    }
  }
}

// ── Operators tab ─────────────────────────────────────────────────────────────

class _OperatorsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opsAsync = ref.watch(allOperatorsAdminProvider);

    return opsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => VoyaErrorState(
        message: e.toString(),
        onRetry: () => ref.invalidate(allOperatorsAdminProvider),
      ),
      data: (operators) {
        if (operators.isEmpty) {
          return const VoyaEmptyState(
            icon: Icons.directions_bus_outlined,
            title: 'No operators yet',
            subtitle: 'Operators will appear here once they register.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(allOperatorsAdminProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: operators.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) =>
                _OperatorCard(operator: operators[i], ref: ref),
          ),
        );
      },
    );
  }
}

class _OperatorCard extends StatelessWidget {
  final Map<String, dynamic> operator;
  final WidgetRef ref;
  const _OperatorCard({required this.operator, required this.ref});

  @override
  Widget build(BuildContext context) {
    final name = operator['name'] as String? ?? 'Unknown';
    final contact = operator['contact_person'] as String? ?? '';
    final phone = operator['phone'] as String? ?? '';
    final isActive = operator['is_active'] as bool? ?? false;

    // Embedded counts from Supabase select with (count)
    final schedules = operator['bus_schedules'];
    final members = operator['operator_members'];
    final scheduleCount = schedules is List && schedules.isNotEmpty
        ? (schedules.first['count'] as num?)?.toInt() ?? 0
        : 0;
    final memberCount = members is List && members.isNotEmpty
        ? (members.first['count'] as num?)?.toInt() ?? 0
        : 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: (isActive ? VoyaTheme.primary : VoyaTheme.textSecondary)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.directions_bus_rounded,
                    size: 20,
                    color: isActive
                        ? VoyaTheme.primary
                        : VoyaTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      if (contact.isNotEmpty)
                        Text(contact,
                            style: const TextStyle(
                                fontSize: 12,
                                color: VoyaTheme.textSecondary)),
                    ],
                  ),
                ),
                Switch(
                  value: isActive,
                  activeThumbColor: VoyaTheme.primary,
                  onChanged: (val) async {
                    try {
                      await AdminService().setOperatorActive(
                        operator['id'] as String,
                        active: val,
                      );
                      ref.invalidate(allOperatorsAdminProvider);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Could not update operator: $e')),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                _MetaChip(
                    icon: Icons.route_rounded,
                    label: '$scheduleCount routes'),
                const SizedBox(width: 12),
                _MetaChip(
                    icon: Icons.group_rounded,
                    label: '$memberCount members'),
                if (phone.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  _MetaChip(
                      icon: Icons.phone_outlined, label: phone),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: VoyaTheme.textSecondary),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(
                fontSize: 12, color: VoyaTheme.textSecondary)),
      ],
    );
  }
}
