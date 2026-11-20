import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  bool _done = false;
  bool _obscure = true;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _passCtrl.text),
      );
      if (mounted) setState(() => _done = true);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: VoyaTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // No back button — user must complete or cancel intentionally
        automaticallyImplyLeading: false,
        title: const Text('Set New Password'),
        backgroundColor: Colors.transparent,
        foregroundColor: VoyaTheme.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _done ? _buildSuccess() : _buildForm(),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: VoyaTheme.success.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_circle_outline_rounded,
            size: 44,
            color: VoyaTheme.success,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Password updated!',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          'Your password has been changed. You can now use the app normally.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: VoyaTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 36),
        VoyaButton(
          label: 'Continue to App',
          onPressed: () => context.go('/'),
          width: double.infinity,
        ),
      ],
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose a new password',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Must be at least 8 characters.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: VoyaTheme.textSecondary),
          ),
          const SizedBox(height: 36),
          VoyaTextField(
            controller: _passCtrl,
            label: 'New password',
            obscureText: _obscure,
            prefixIcon: Icons.lock_outline,
            suffixIcon: _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            onSuffixTap: () => setState(() => _obscure = !_obscure),
            validator: (v) => (v == null || v.length < 8)
                ? 'Password must be at least 8 characters'
                : null,
          ),
          const SizedBox(height: 16),
          VoyaTextField(
            controller: _confirmCtrl,
            label: 'Confirm new password',
            obscureText: _obscure,
            prefixIcon: Icons.lock_outline,
            validator: (v) =>
                v != _passCtrl.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 36),
          VoyaButton(
            label: 'Update Password',
            loading: _loading,
            onPressed: _updatePassword,
            width: double.infinity,
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: () => context.go('/auth/login'),
              child: const Text(
                'Cancel',
                style: TextStyle(color: VoyaTheme.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
