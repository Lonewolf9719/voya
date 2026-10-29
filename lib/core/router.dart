import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/home/main_shell.dart';
import '../screens/booking/results_screen.dart';
import '../screens/booking/booking_flow_screen.dart';
import '../screens/booking/confirmation_screen.dart';
import '../screens/booking/payment_pending_screen.dart';
import '../screens/tickets/ticket_screen.dart';
import '../screens/operator/operator_dashboard.dart';
import '../screens/operator/operator_onboarding_screen.dart';
import '../screens/admin/admin_screen.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();

GoRouter buildRouter() {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/',
    redirect: (context, state) {
      final session = Supabase.instance.client.auth.currentSession;
      final isLoggedIn = session != null;
      final onAuth = state.matchedLocation.startsWith('/auth');
      // Allow the reset-password screen even when already logged in
      // (Supabase creates a recovery session before we can set the new password)
      final onReset = state.matchedLocation == '/reset-password';

      if (!isLoggedIn && !onAuth && !onReset) return '/auth/login';
      if (isLoggedIn && onAuth) return '/';
      return null;
    },
    routes: [
      // Main shell with bottom nav
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (c, s) => const SearchTabPlaceholder()),
          GoRoute(path: '/bookings', builder: (c, s) => const BookingsTabPlaceholder()),
          GoRoute(path: '/profile', builder: (c, s) => const ProfileTabPlaceholder()),
        ],
      ),
      // Auth
      GoRoute(
        path: '/auth/login',
        builder: (c, s) => const LoginScreen(),
        routes: [
          GoRoute(path: 'signup', builder: (c, s) => const SignupScreen()),
          GoRoute(path: 'forgot', builder: (c, s) => const ForgotPasswordScreen()),
        ],
      ),
      // Password reset — outside /auth so the recovery session doesn't get
      // redirected to home by the isLoggedIn && onAuth guard above.
      GoRoute(
        path: '/reset-password',
        builder: (c, s) => const ResetPasswordScreen(),
      ),
      // Search results
      GoRoute(
        path: '/results',
        builder: (c, s) => const ResultsScreen(),
      ),
      // Booking flow
      GoRoute(
        path: '/booking',
        builder: (c, s) => const BookingFlowScreen(),
      ),
      // Confirmation — booking object passed via extra
      GoRoute(
        path: '/booking/confirmation',
        builder: (c, s) {
          final booking = s.extra as Booking?;
          return ConfirmationScreen(booking: booking);
        },
      ),
      // Payment pending — mobile money USSD approval
      GoRoute(
        path: '/payment-pending',
        builder: (c, s) {
          final booking = s.extra as Booking?;
          if (booking == null) return const ConfirmationScreen(booking: null);
          return PaymentPendingScreen(booking: booking);
        },
      ),
      // Ticket
      GoRoute(
        path: '/ticket/:id',
        builder: (c, s) => TicketScreen(bookingId: s.pathParameters['id']!),
      ),
      // Operator
      GoRoute(
        path: '/operator',
        builder: (c, s) => const OperatorDashboard(),
        routes: [
          GoRoute(
            path: 'onboarding',
            builder: (c, s) => const OperatorOnboardingScreen(),
          ),
        ],
      ),
      // Admin
      GoRoute(
        path: '/admin',
        builder: (c, s) => const AdminScreen(),
      ),
    ],
    errorBuilder: (c, s) => Scaffold(
      body: Center(child: Text('Page not found: ${s.uri}')),
    ),
  );
}

// Placeholder widgets that MainShell swaps in — real widgets are in screens/home/
class SearchTabPlaceholder extends StatelessWidget {
  const SearchTabPlaceholder({super.key});
  @override
  Widget build(BuildContext context) {
    // Immediately redirect into the real search screen provided by MainShell
    return const SizedBox.shrink();
  }
}

class BookingsTabPlaceholder extends StatelessWidget {
  const BookingsTabPlaceholder({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class ProfileTabPlaceholder extends StatelessWidget {
  const ProfileTabPlaceholder({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
