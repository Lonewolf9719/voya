import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../core/router_refresh.dart';
import '../../providers/auth_provider.dart';
import '../../services/operator_service.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class OperatorOnboardingScreen extends ConsumerStatefulWidget {
  const OperatorOnboardingScreen({super.key});

  @override
  ConsumerState<OperatorOnboardingScreen> createState() =>
      _OperatorOnboardingScreenState();
}

class _OperatorOnboardingScreenState
    extends ConsumerState<OperatorOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _contactCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    try {
      await OperatorService().registerOperator(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        contactPerson: _contactCtrl.text.trim(),
        description: _descCtrl.text.trim(),
      );

      await ref.read(profileNotifierProvider.notifier).refresh();
      await routerRefresh.refresh();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Application received. An admin must approve your company before routes go live.',
            ),
            backgroundColor: VoyaTheme.success,
          ),
        );
        context.go('/operator');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Registration failed: $e'),
            backgroundColor: VoyaTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Become an Operator'),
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Hero ──────────────────────────────────────────────────────
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: VoyaTheme.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.directions_bus_rounded,
                        size: 36,
                        color: VoyaTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Register your bus company',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Set up your operator profile to start managing routes and bookings on Voya.',
                      style: TextStyle(
                          fontSize: 13, color: VoyaTheme.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // ── Form ──────────────────────────────────────────────────────
              const Text(
                'Company Details',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              VoyaTextField(
                controller: _nameCtrl,
                label: 'Company name',
                prefixIcon: Icons.business_rounded,
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Company name is required' : null,
              ),
              const SizedBox(height: 12),
              VoyaTextField(
                controller: _contactCtrl,
                label: 'Contact person',
                prefixIcon: Icons.person_outline,
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              VoyaTextField(
                controller: _phoneCtrl,
                label: 'Contact phone',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Phone number is required' : null,
              ),
              const SizedBox(height: 12),
              VoyaTextField(
                controller: _emailCtrl,
                label: 'Contact email (optional)',
                prefixIcon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              VoyaTextField(
                controller: _descCtrl,
                label: 'Brief description (optional)',
                prefixIcon: Icons.notes_rounded,
                maxLines: 3,
              ),
              const SizedBox(height: 28),

              // ── Info banner ───────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VoyaTheme.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: VoyaTheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded,
                        size: 18, color: VoyaTheme.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Your company stays inactive until an admin approves it. You will be the account owner.',
                        style: TextStyle(
                            fontSize: 12, color: VoyaTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              VoyaButton(
                label: 'Register Operator',
                loading: _saving,
                width: double.infinity,
                icon: Icons.check_circle_outline_rounded,
                onPressed: _register,
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
