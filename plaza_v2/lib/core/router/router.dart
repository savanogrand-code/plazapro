import '../config/env.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/auth_screens.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/chat/chat_screens.dart';
import '../../features/create/create_listing_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/housing/housing_screens.dart';
import '../../features/marketplace/market_screens.dart';
import '../../features/profile/profile_screens.dart';
import '../../features/saved/saved_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/verification/verification_screen.dart';
import '../../features/roommates/roommate_screens.dart';
import '../../features/events/event_screens.dart';
import '../../features/map/housing_map_screen.dart';
import '../../features/notifications/notification_screens.dart';
import '../data/models/models.dart';
import '../providers.dart';

/// Re-runs redirects whenever auth changes.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
  }
}

const _public = {'/welcome', '/sign-in', '/sign-up'};
const _guestBrowsable = ['/housing', '/market', '/events']; // let visitors look around
// Lite web only: paths that need the Android app.
const _appOnly = ['/events', '/create', '/verify', '/roommates/new'];

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: _AuthListenable(ref),
    redirect: (context, state) {
      final signedIn = ref.read(currentUserIdProvider) != null;
      final loc = state.matchedLocation;
      if (signedIn && _public.contains(loc)) return '/';
      if (Env.lite && _appOnly.any(loc.startsWith)) return '/';
      if (Env.lite && loc == '/') return null; // home is open to visitors on the web
      if (!signedIn && !_public.contains(loc) && !_guestBrowsable.any(loc.startsWith)) return '/welcome';
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/housing', builder: (_, _) => const HousingScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/market', builder: (_, _) => const MarketScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/chats', builder: (_, _) => const ChatsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      GoRoute(path: '/housing/map', builder: (_, _) => const HousingMapScreen()),
      GoRoute(path: '/housing/:id', builder: (_, s) => HousingDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/market/:id', builder: (_, s) => MarketDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/chats/:id', builder: (_, s) => ChatThreadScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/saved', builder: (_, _) => const SavedScreen()),
      GoRoute(path: '/roommates', builder: (_, _) => const RoommatesScreen()),
      GoRoute(path: '/roommates/new', builder: (_, _) => const CreateRoommateScreen()),
      GoRoute(path: '/roommates/requests', builder: (_, _) => const HandshakesScreen()),
      GoRoute(path: '/roommates/:id', builder: (_, s) => RoommateDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/events', builder: (_, _) => const EventsScreen()),
      GoRoute(path: '/events/new', builder: (_, _) => const CreateEventScreen()),
      GoRoute(path: '/events/:id', builder: (_, s) => EventDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/tickets', builder: (_, _) => const TicketsScreen()),
      GoRoute(path: '/tickets/:id', builder: (_, s) => TicketPassScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/verification', builder: (_, _) => const VerificationScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/profile/edit', builder: (_, _) => const EditProfileScreen()),
      GoRoute(path: '/create/housing', builder: (_, _) => const CreateListingScreen(kind: ListingKind.housing)),
      GoRoute(path: '/create/item', builder: (_, _) => const CreateListingScreen(kind: ListingKind.marketplace)),
    ],
  );
});
