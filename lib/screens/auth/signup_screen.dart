import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/voya_button.dart';
import '../../widgets/voya_text_field.dart';

class SignupScreen extends StatefulWidget {
  final String role;
  const SignupScreen({super.key, this.role = 'passenger'});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  bool _obscurePass = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final res = await AuthService().signUp(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
      );

      // Supabase v2 prevents email enumeration by returning a successful
      // response even when the email is already registered, but the user
      // object will have an empty identities list in that case.
      if (res.user?.identities?.isEmpty == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'An account with this email already exists. Try signing in instead.',
              ),
              backgroundColor: VoyaTheme.error,
            ),
          );
        }
        return;
      }

      if (mounted) {
        final msg = widget.role == 'operator'
            ? 'Account created as a passenger. Confirm your email, sign in, then register your company. An admin must approve it.'
            : 'Account created! Check your email to confirm.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: VoyaTheme.success),
        );
        context.go('/auth/login');
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: VoyaTheme.error),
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
        title: const Text('Create Account'),
        leading: const BackButton(),
        backgroundColor: Colors.transparent,
        foregroundColor: VoyaTheme.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Join Voya',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: (widget.role == 'operator'
                                ? const Color(0xFF0F4C75)
                                : VoyaTheme.primary)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.role == 'operator'
                                ? Icons.directions_bus_filled_rounded
                                : Icons.person_rounded,
                            size: 13,
                            color: widget.role == 'operator'
                                ? const Color(0xFF0F4C75)
                                : VoyaTheme.primary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.role == 'operator'
                                ? 'OPERATOR ACCOUNT'
                                : 'PASSENGER ACCOUNT',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: widget.role == 'operator'
                                  ? const Color(0xFF0F4C75)
                                  : VoyaTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Travel smarter across Zambia',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: VoyaTheme.textSecondary)),
                const SizedBox(height: 28),
                VoyaTextField(
                  controller: _nameCtrl,
                  label: 'Full name',
                  prefixIcon: Icons.person_outline,
                  validator: (v) =>
                      v?.isEmpty == true ? 'Full name is required' : null,
                ),
                const SizedBox(height: 16),
                VoyaTextField(
                  controller: _emailCtrl,
                  label: 'Email address',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  validator: (v) {
                    if (v?.isEmpty == true) return 'Email is required';
                    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(v!)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                VoyaTextField(
                  controller: _phoneCtrl,
                  label: 'Phone number (optional)',
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                ),
                const SizedBox(height: 16),
                VoyaTextField(
                  controller: _passCtrl,
                  label: 'Password',
                  obscureText: _obscurePass,
                  prefixIcon: Icons.lock_outline,
                  suffixIcon: _obscurePass
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  onSuffixTap: () =>
                      setState(() => _obscurePass = !_obscurePass),
                  validator: (v) {
                    if (v == null || v.length < 8) {
                      return 'Password must be at least 8 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                VoyaTextField(
                  controller: _confirmCtrl,
                  label: 'Confirm password',
                  obscureText: _obscurePass,
                  prefixIcon: Icons.lock_outline,
                  validator: (v) =>
                      v != _passCtrl.text ? 'Passwords do not match' : null,
                ),
                const SizedBox(height: 32),
                VoyaButton(
                  label: 'Create Account',
                  loading: _loading,
                  onPressed: _signUp,
                  width: double.infinity,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already have an account?',
                        style: Theme.of(context).textTheme.bodyMedium),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
