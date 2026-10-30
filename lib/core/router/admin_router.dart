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
    initialLocation: '/',
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final isAuthLoading = authState.isLoading || profileState.isLoading;
      if (isAuthLoading) return null;

      final user = authState.value;
      final profile = profileState.value;
      final isSigningIn = state.matchedLocation == '/signin';
      final isAccessDenied = state.matchedLocation == '/access-denied';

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
