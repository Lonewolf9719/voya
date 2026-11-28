import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';
import '../screens/assistant/assistant_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/reset_password_screen.dart';
import '../screens/auth/role_selection_screen.dart';
import '../screens/home/main_shell.dart';
import '../screens/home/search_screen.dart';
import '../screens/tickets/my_bookings_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/booking/results_screen.dart';
import '../screens/booking/booking_flow_screen.dart';
import '../screens/booking/confirmation_screen.dart';
import '../screens/booking/payment_pending_screen.dart';
import '../screens/tickets/ticket_screen.dart';
import '../screens/operator/conductor_scan_screen.dart';
import '../screens/operator/operator_dashboard.dart';
import '../screens/operator/operator_onboarding_screen.dart';
import '../screens/admin/admin_screen.dart';
import '../screens/language_picker_screen.dart';
import 'router_refresh.dart';

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>();

GoRouter buildRouter() {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/',
    refreshListenable: routerRefresh,
    redirect: (context, state) async {
      final location = state.matchedLocation;
      final session = Supabase.instance.client.auth.currentSession;
      final isLoggedIn = session != null;
      final onAuth = location.startsWith('/auth');
      final onReset = location == '/reset-password';

      if (!isLoggedIn && !onAuth && !onReset) return '/auth/login';
      if (isLoggedIn && onAuth && !onReset) return '/';
      if (!isLoggedIn) return null;

      await routerRefresh.ensureRole();
      final role = routerRefresh.role;
      if (location.startsWith('/admin') && role != 'admin') return '/';
      // Passengers open /operator/onboarding to register. The dashboard
      // itself stays limited to operator, conductor, and admin.
      if (location.startsWith('/operator') &&
          location != '/operator/onboarding' &&
          role != 'operator' &&
          role != 'admin' &&
          role != 'conductor') {
        return '/';
      }
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (c, s) => const SearchScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/bookings',
                builder: (c, s) => const MyBookingsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/profile', builder: (c, s) => const ProfileScreen()),
          ]),
        ],
      ),
      GoRoute(
        path: '/language-picker',
        builder: (c, s) => const LanguagePickerScreen(),
      ),
      GoRoute(
        path: '/auth/login',
        builder: (c, s) => const LoginScreen(),
        routes: [
          GoRoute(path: 'role', builder: (c, s) => const RoleSelectionScreen()),
          GoRoute(
            path: 'signup',
            builder: (c, s) => SignupScreen(
              role: (s.extra as String?) ?? 'passenger',
            ),
          ),
          GoRoute(
              path: 'forgot', builder: (c, s) => const ForgotPasswordScreen()),
        ],
      ),
      GoRoute(
        path: '/reset-password',
        builder: (c, s) => const ResetPasswordScreen(),
      ),
      GoRoute(path: '/results', builder: (c, s) => const ResultsScreen()),
      GoRoute(path: '/booking', builder: (c, s) => const BookingFlowScreen()),
      GoRoute(
        path: '/booking/confirmation',
        builder: (c, s) => ConfirmationScreen(booking: s.extra as Booking?),
      ),
      GoRoute(
        path: '/payment-pending',
        builder: (c, s) {
          final booking = s.extra as Booking?;
          if (booking == null) return const ConfirmationScreen(booking: null);
          return PaymentPendingScreen(booking: booking);
        },
      ),
      GoRoute(
        path: '/ticket/:id',
        builder: (c, s) => TicketScreen(bookingId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/assistant',
        builder: (c, s) => const AssistantScreen(),
      ),
      GoRoute(
        path: '/operator',
        builder: (c, s) => const OperatorDashboard(),
        routes: [
          GoRoute(
            path: 'onboarding',
            builder: (c, s) => const OperatorOnboardingScreen(),
          ),
          GoRoute(
            path: 'scan',
            builder: (c, s) => const ConductorScanScreen(),
          ),
        ],
      ),
      GoRoute(path: '/admin', builder: (c, s) => const AdminScreen()),
    ],
    errorBuilder: (c, s) => Scaffold(
      body: Center(child: Text('Page not found: ${s.uri}')),
    ),
  );
}
