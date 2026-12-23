import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_constants.dart';
import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/screens/admin_verifications_screen.dart';
import '../../features/admin/screens/admin_reports_screen.dart';
import '../../features/admin/screens/admin_campuses_screen.dart';
import '../../features/admin/screens/admin_payouts_screen.dart';
import '../../features/admin/screens/admin_sections_screen.dart';
import '../../features/admin/screens/admin_users_screen.dart';
import '../../features/admin/screens/admin_listings_screen.dart';
import '../../features/admin/screens/admin_food_screen.dart';
import '../../features/admin/screens/admin_events_screen.dart';
import '../../features/admin/screens/admin_academics_screen.dart';
import '../../features/admin/screens/admin_academics_ingestion_screen.dart';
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

// ─── Auth refresh notifier ────────────────────────────────────────────────────
/// Listens to Riverpod auth providers and calls notifyListeners() so that
/// GoRouter's refreshListenable re-evaluates the redirect without recreating
/// the entire GoRouter instance.
class _AdminAuthNotifier extends ChangeNotifier {
  _AdminAuthNotifier(Ref ref) {
    ref.listen<AsyncValue<dynamic>>(authUserProvider, (prev, next) {
      notifyListeners();
    });
    ref.listen<AsyncValue<dynamic>>(userProfileProvider, (prev, next) {
      notifyListeners();
    });
  }
}

// ─── Admin Router ─────────────────────────────────────────────────────────────
final adminRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _AdminAuthNotifier(ref);

  final router = GoRouter(
    initialLocation: '/',
    debugLogDiagnostics: false,
    refreshListenable: notifier,
    errorBuilder: (context, state) => const AdminAccessDeniedScreen(),
    redirect: (context, state) {
      final authState = ref.read(authUserProvider);
      final profileState = ref.read(userProfileProvider);
      final currentLocation = state.matchedLocation;
      final isSplash = currentLocation == '/splash' || currentLocation == '/admin/splash';
      final isLogin = currentLocation == '/login' ||
          currentLocation == '/admin/login' ||
          currentLocation == '/signin' ||
          currentLocation == '/admin/signin' ||
          currentLocation == '/auth/ops-dispatch' ||
          currentLocation == '/ops-dispatch';
      final isAccessDenied = currentLocation == '/access-denied' ||
          currentLocation == '/admin/access-denied';

      // ── PRIORITY 1: INITIAL AUTH RESOLUTION ──
      if (authState.isLoading) {
        return isSplash ? null : '/splash';
      }

      // ── PRIORITY 2: UNAUTHENTICATED VISITORS ──
      final user = authState.value ?? Supabase.instance.client.auth.currentUser;
      if (user == null) {
        return isLogin ? null : '/login';
      }

      // ── PRIORITY 3: PROFILE RESOLUTION FOR SIGNED-IN USER ──
      if (profileState.isLoading && profileState.value == null) {
        return isSplash ? null : '/splash';
      }

      final profile = profileState.value;
      final role = profile?.role;
      final isStaff = (role == 'admin' || role == 'super_admin' || role == 'moderator') &&
          profile?.isSuspended != true;

      // ── PRIORITY 4: STAFF ACCESS AUTHORIZATION ──
      if (isStaff) {
        // Staff on login/splash -> take directly to dashboard
        if (isLogin || isSplash) {
          return '/';
        }
        return null; // Grant access to all admin console routes
      } else {
        // Logged in as non-staff (e.g. regular student)
        return isAccessDenied ? null : '/access-denied';
      }
    },
    routes: [
      // Splash loader screen
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _AdminLoadingScreen(),
      ),
      GoRoute(
        path: '/admin/splash',
        builder: (context, state) => const _AdminLoadingScreen(),
      ),
      // Staff Sign-In Screen (Password & Magic Link)
      GoRoute(
        path: '/login',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/admin/login',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/signin',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/admin/signin',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/ops-dispatch',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      GoRoute(
        path: '/auth/ops-dispatch',
        builder: (context, state) => const AdminLoginScreen(),
      ),
      // Role Access Denied Screen (with sign out and student app switch)
      GoRoute(
        path: '/access-denied',
        builder: (context, state) => const AdminAccessDeniedScreen(),
      ),
      GoRoute(
        path: '/admin/access-denied',
        builder: (context, state) => const AdminAccessDeniedScreen(),
      ),
      GoRoute(
        path: '/exit-stealth',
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
            path: '/campuses',
            builder: (context, state) => const AdminCampusesScreen(),
          ),
          GoRoute(
            path: '/sections',
            builder: (context, state) => const AdminSectionsScreen(),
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
            path: '/payouts',
            builder: (context, state) => const AdminPayoutsScreen(),
          ),
          GoRoute(
            path: '/transactions',
            builder: (context, state) => const AdminTransactionsScreen(),
          ),
          GoRoute(
            path: '/team',
            redirect: (context, state) {
              final role = ref.read(userProfileProvider).value?.role;
              return role == 'super_admin' ? null : '/access-denied';
            },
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
            path: '/admin/academics/ingest',
            builder: (context, state) => const AdminAcademicsIngestionScreen(),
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
            redirect: (context, state) {
              final role = ref.read(userProfileProvider).value?.role;
              return role == 'super_admin' ? null : '/access-denied';
            },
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

  ref.onDispose(() {
    notifier.dispose();
    router.dispose();
  });

  return router;
});

// ─── Admin Loading Screen ────────────────────────────────────────────────────
/// Shown only during the brief Supabase auth-resolution window.
/// Replaces the student-app SplashScreen for the admin portal.
class _AdminLoadingScreen extends ConsumerStatefulWidget {
  const _AdminLoadingScreen();

  @override
  ConsumerState<_AdminLoadingScreen> createState() => _AdminLoadingScreenState();
}

class _AdminLoadingScreenState extends ConsumerState<_AdminLoadingScreen> {
  bool _showTimeoutAction = false;
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    _timeoutTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showTimeoutAction = true);
    });
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0B0A),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
              const SizedBox(height: 36),
              // Amber dot loader
              const _AdminDotLoader(),

              if (_showTimeoutAction) ...[
                const SizedBox(height: 28),
                const Text(
                  'Connection is taking longer than usual...',
                  style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        ref.invalidate(authUserProvider);
                        ref.invalidate(userProfileProvider);
                        context.go('/');
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Retry'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFFB86B00)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => context.go('/signin'),
                      icon: const Icon(Icons.login_rounded, size: 16),
                      label: const Text('Sign In'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB86B00),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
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

/// Stealth Exit Screen
/// Automatically redirects unauthorized browsers to the public landing page
class _AdminStealthExitScreen extends StatefulWidget {
  const _AdminStealthExitScreen();

  @override
  State<_AdminStealthExitScreen> createState() => _AdminStealthExitScreenState();
}

class _AdminStealthExitScreenState extends State<_AdminStealthExitScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Sign out any non-staff session that landed here via the redirect guard.
      // Doing this here (outside the redirect callback) avoids infinite redirect loops.
      Supabase.instance.client.auth.signOut();
      if (kIsWeb) {
        launchUrl(
          Uri.parse(AppConstants.landingUrl),
          webOnlyWindowName: '_self',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0C0B0A),
      body: Center(
        child: SizedBox.shrink(),
      ),
    );
  }
}
