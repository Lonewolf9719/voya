import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _editing = false;
  bool _saving = false;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _startEditing(profile) {
    _nameCtrl.text = profile.fullName ?? '';
    _phoneCtrl.text = profile.phone ?? '';
    setState(() => _editing = true);
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      await ref.read(profileNotifierProvider.notifier).updateProfile(
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
      );
      setState(() => _editing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated'), backgroundColor: VoyaTheme.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e'), backgroundColor: VoyaTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sign Out', style: TextStyle(color: VoyaTheme.error))),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(authServiceProvider).signOut();
      if (mounted) context.go('/auth/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (!_editing)
            profileAsync.whenOrNull(
              data: (p) => p != null
                  ? IconButton(
                      icon: const Icon(Icons.edit_rounded),
                      onPressed: () => _startEditing(p),
                    )
                  : null,
            ) ?? const SizedBox.shrink(),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (profile) {
          if (profile == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Not signed in'),
                  TextButton(
                    onPressed: () => context.go('/auth/login'),
                    child: const Text('Sign In'),
                  ),
                ],
              ),
            );
          }

          final isOperator = profile.isOperator || profile.operatorId != null;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const SizedBox(height: 12),
                // Avatar
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: VoyaTheme.primary.withValues(alpha: 0.1),
                        child: Text(
                          profile.displayName.isNotEmpty
                              ? profile.displayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: VoyaTheme.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  profile.displayName,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                _RoleBadge(role: profile.role),
                const SizedBox(height: 24),
                if (_editing) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Edit Profile',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 16),
                          VoyaTextField(
                            controller: _nameCtrl,
                            label: 'Full name',
                            prefixIcon: Icons.person_outline,
                            textCapitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: 12),
                          VoyaTextField(
                            controller: _phoneCtrl,
                            label: 'Phone number',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: VoyaButton(
                                  label: 'Cancel',
                                  outlined: true,
                                  onPressed: () => setState(() => _editing = false),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: VoyaButton(
                                  label: 'Save',
                                  loading: _saving,
                                  onPressed: _saveProfile,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  // ── Profile info ─────────────────────────────────────────
                  Card(
                    child: Column(
                      children: [
                        _ProfileTile(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: profile.email ?? 'N/A',
                        ),
                        const Divider(height: 1, indent: 56),
                        _ProfileTile(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value: profile.phone ?? 'Not set',
                        ),
                        const Divider(height: 1, indent: 56),
                        _ProfileTile(
                          icon: Icons.verified_user_outlined,
                          label: 'Role',
                          value: profile.role,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Operator section ──────────────────────────────────────
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: VoyaTheme.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.directions_bus_rounded,
                                color: VoyaTheme.primary, size: 20),
                          ),
                          title: Text(
                            isOperator ? 'Operator Dashboard' : 'Become an Operator',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            isOperator
                                ? 'Manage routes, schedules & bookings'
                                : 'Register your bus company on Voya',
                            style: const TextStyle(
                                fontSize: 12, color: VoyaTheme.textSecondary),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            if (isOperator) {
                              context.push('/operator');
                            } else {
                              context.push('/operator/onboarding');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Admin panel entry (admin only) ────────────────────────
                  if (profile.isAdmin) ...[
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.admin_panel_settings_rounded,
                                  color: Color(0xFF7C3AED), size: 20),
                            ),
                            title: const Text(
                              'Admin Panel',
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: const Text(
                              'Manage users, operators & platform',
                              style: TextStyle(
                                  fontSize: 12, color: VoyaTheme.textSecondary),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/admin'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── App settings ──────────────────────────────────────────
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.notifications_outlined),
                          title: const Text('Notifications'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {},
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: const Icon(Icons.help_outline_rounded),
                          title: const Text('Help & Support'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {},
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: const Text('About Voya'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {},
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                VoyaButton(
                  label: 'Sign Out',
                  outlined: true,
                  color: VoyaTheme.error,
                  width: double.infinity,
                  icon: Icons.logout_rounded,
                  onPressed: _signOut,
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _ProfileTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: VoyaTheme.textSecondary, size: 22),
      title: Text(label,
          style: const TextStyle(fontSize: 12, color: VoyaTheme.textSecondary)),
      subtitle: Text(value,
          style: const TextStyle(fontSize: 14, color: VoyaTheme.textPrimary)),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  Color get _color {
    switch (role) {
      case 'admin':    return const Color(0xFF7C3AED);
      case 'operator': return VoyaTheme.primary;
      default:         return VoyaTheme.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        role.toUpperCase(),
        style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.bold, color: _color),
      ),
    );
  }
}
