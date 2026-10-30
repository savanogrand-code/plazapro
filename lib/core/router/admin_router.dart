import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/screens/admin_verifications_screen.dart';
import '../../features/admin/screens/admin_reports_screen.dart';
import '../../features/admin/screens/admin_users_screen.dart';
import '../../features/admin/screens/admin_listings_screen.dart';
import '../../features/admin/screens/admin_food_screen.dart';
import '../../features/admin/screens/admin_events_screen.dart';
import '../../features/admin/screens/admin_academics_screen.dart';
import '../../features/admin/screens/admin_roommates_screen.dart';
import '../../features/admin/screens/admin_announcements_screen.dart';
import '../../features/admin/screens/admin_push_screen.dart';
import '../../features/admin/screens/admin_analytics_screen.dart';
import '../../features/admin/screens/admin_audit_screen.dart';
import '../../features/admin/screens/admin_transactions_screen.dart';
import '../../features/admin/screens/admin_team_screen.dart';
import '../../features/admin/screens/admin_ambassadors_screen.dart';
import '../../features/admin/screens/admin_login_screen.dart';
import '../../features/admin/screens/admin_access_denied_screen.dart';
import '../../features/admin/widgets/admin_shell.dart';
import '../../features/auth/providers/auth_provider.dart';

final adminRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authUserProvider);
  final profileState = ref.watch(userProfileProvider);

  return GoRouter(
    initialLocation: '/signin',
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final isAuthLoading = authState.isLoading || profileState.isLoading;
      // While loading, show the admin splash (loading) screen
      if (isAuthLoading) {
        return state.matchedLocation == '/splash' ? null : '/splash';
      }

      final user = authState.value;
      final profile = profileState.value;
      final isSigningIn = state.matchedLocation == '/signin';
      final isAccessDenied = state.matchedLocation == '/access-denied';
      final isSplash = state.matchedLocation == '/splash';

      // Once auth resolves, leave the splash
      if (isSplash) {
        if (user == null) return '/signin';
        final role = profile?.role;
        final isStaff =
            role == 'admin' || role == 'super_admin' || role == 'moderator';
        return isStaff ? '/' : '/access-denied';
      }

      if (user == null) {
        return isSigningIn ? null : '/signin';
      }

      final role = profile?.role;
      final isStaff = role == 'admin' || role == 'super_admin' || role == 'moderator';

      if (!isStaff) {
        return isAccessDenied ? null : '/access-denied';
      }

      if (isSigningIn || isAccessDenied) {
        return '/';
      }

      return null;
    },
    routes: [
      // Admin splash — shown only during initial auth loading
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _AdminLoadingScreen(),
      ),
      GoRoute(
        path: '/signin',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/access-denied',
        builder: (context, state) => const AdminAccessDeniedScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AdminShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: '/verifications',
            builder: (context, state) => const AdminVerificationsScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const AdminReportsScreen(),
          ),
          GoRoute(
            path: '/users',
            builder: (context, state) => const AdminUsersScreen(),
          ),
          GoRoute(
            path: '/listings',
            builder: (context, state) => const AdminListingsScreen(),
          ),
          GoRoute(
            path: '/food',
            builder: (context, state) => const AdminFoodScreen(),
          ),
          GoRoute(
            path: '/events',
            builder: (context, state) => const AdminEventsScreen(),
          ),
          GoRoute(
            path: '/academics',
            builder: (context, state) => const AdminAcademicsScreen(),
          ),
          GoRoute(
            path: '/roommates',
            builder: (context, state) => const AdminRoommatesScreen(),
          ),
          GoRoute(
            path: '/announcements',
            builder: (context, state) => const AdminAnnouncementsScreen(),
          ),
          GoRoute(
            path: '/push',
            builder: (context, state) => const AdminPushScreen(),
          ),
          GoRoute(
            path: '/analytics',
            builder: (context, state) => const AdminAnalyticsScreen(),
          ),
          GoRoute(
            path: '/audit',
            builder: (context, state) => const AdminAuditScreen(),
          ),
          GoRoute(
            path: '/transactions',
            builder: (context, state) => const AdminTransactionsScreen(),
          ),
          GoRoute(
            path: '/team',
            builder: (context, state) => const AdminTeamScreen(),
          ),
          GoRoute(
            path: '/ambassadors',
            builder: (context, state) => const AdminAmbassadorsScreen(),
          ),
          // Backward-compatible prefixed routes
          GoRoute(
            path: '/admin/verifications',
            builder: (context, state) => const AdminVerificationsScreen(),
          ),
          GoRoute(
            path: '/admin/reports',
            builder: (context, state) => const AdminReportsScreen(),
          ),
          GoRoute(
            path: '/admin/users',
            builder: (context, state) => const AdminUsersScreen(),
          ),
          GoRoute(
            path: '/admin/listings',
            builder: (context, state) => const AdminListingsScreen(),
          ),
          GoRoute(
            path: '/admin/food',
            builder: (context, state) => const AdminFoodScreen(),
          ),
          GoRoute(
            path: '/admin/events',
            builder: (context, state) => const AdminEventsScreen(),
          ),
          GoRoute(
            path: '/admin/academics',
            builder: (context, state) => const AdminAcademicsScreen(),
          ),
          GoRoute(
            path: '/admin/roommates',
            builder: (context, state) => const AdminRoommatesScreen(),
          ),
          GoRoute(
            path: '/admin/announcements',
            builder: (context, state) => const AdminAnnouncementsScreen(),
          ),
          GoRoute(
            path: '/admin/push',
            builder: (context, state) => const AdminPushScreen(),
          ),
          GoRoute(
            path: '/admin/analytics',
            builder: (context, state) => const AdminAnalyticsScreen(),
          ),
          GoRoute(
            path: '/admin/audit',
            builder: (context, state) => const AdminAuditScreen(),
          ),
          GoRoute(
            path: '/admin/transactions',
            builder: (context, state) => const AdminTransactionsScreen(),
          ),
          GoRoute(
            path: '/admin/team',
            builder: (context, state) => const AdminTeamScreen(),
          ),
          GoRoute(
            path: '/admin/ambassadors',
            builder: (context, state) => const AdminAmbassadorsScreen(),
          ),
        ],
      ),
    ],
  );
});

// ─── Admin Loading Screen ────────────────────────────────────────────────────
/// Shown only during the brief Supabase auth-resolution window.
/// Replaces the student-app SplashScreen for the admin portal.
class _AdminLoadingScreen extends StatelessWidget {
  const _AdminLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0B0A),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logo box
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFB86B00), Color(0xFFE08600)],
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1C1917),
                  borderRadius: BorderRadius.circular(22),
                ),
                clipBehavior: Clip.antiAlias,
                padding: const EdgeInsets.all(12),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 20),
            // App name
            const Text(
              'Plaza',
              style: TextStyle(
                fontFamily: 'InstrumentSerif',
                fontSize: 32,
                fontWeight: FontWeight.w400,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Admin Command Center',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 40),
            // Amber dot loader
            const _AdminDotLoader(),
          ],
        ),
      ),
    );
  }
}

class _AdminDotLoader extends StatefulWidget {
  const _AdminDotLoader();

  @override
  State<_AdminDotLoader> createState() => _AdminDotLoaderState();
}

class _AdminDotLoaderState extends State<_AdminDotLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = (_ctrl.value - i * 0.2) % 1.0;
            final s = 0.4 + 0.6 * math.sin(t * math.pi).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.scale(
                scale: s,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFB86B00).withValues(alpha: 0.5 + 0.5 * s),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
