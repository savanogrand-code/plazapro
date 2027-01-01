import '../config/env.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/auth_screens.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/chat/chat_screens.dart' deferred as chat;
import '../../features/create/create_listing_screen.dart' deferred as create;
import '../widgets/section_gate.dart';
import '../../features/home/home_screen.dart';
import '../../features/housing/housing_screens.dart';
import '../../features/marketplace/market_screens.dart';
import '../../features/profile/profile_screens.dart' deferred as profile;
import '../../features/profile/public_profile_screen.dart' deferred as person;
import '../../features/saved/saved_screen.dart';
import '../../features/shop/my_shop_screen.dart' deferred as shop;
import '../../features/shell/app_shell.dart';
import '../../features/shell/get_app_screen.dart';
import '../../features/verification/verification_screen.dart' deferred as verification;
import '../../features/roommates/roommate_screens.dart' deferred as roommates;
import '../../features/events/event_screens.dart' deferred as events;
import '../../features/events/door_screens.dart' deferred as door;
import '../../features/food/food_screens.dart' deferred as food;
import '../../features/food/my_kitchen_screen.dart' deferred as kitchen;
import '../../features/map/housing_map_screen.dart' deferred as map;
import '../../features/services/service_screens.dart' deferred as services;
import '../../features/study/add_paper_screen.dart' deferred as add_paper;
import '../../features/study/study_screens.dart' deferred as study;
import '../../features/wanted/wanted_form.dart' deferred as ask;
import '../../features/wanted/wanted_screens.dart' deferred as wanted;
import '../../features/friday/friday_screen.dart' deferred as friday;
import '../../features/moving/moving_form.dart' deferred as sale_form;
import '../../features/moving/moving_screens.dart' deferred as sale;
import '../../features/takeover/takeover_form.dart' deferred as pass_on;
import '../../features/takeover/takeover_page.dart' deferred as takeover;
import '../../features/notifications/notification_screens.dart';
import '../data/models/models.dart';
import '../providers.dart';
import 'deferred.dart';
import 'web_links.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

/// True after opening a password-reset link, until a new password is saved.
bool passwordRecovery = false;

/// Page to open after coming back from Google, kept across the round trip.
String? _pendingReturn;
const _returnKey = 'auth_return';

Future<void> rememberReturn(String path) async {
  _pendingReturn = path;
  await (await SharedPreferences.getInstance()).setString(_returnKey, path);
}

/// Call at start-up, before the router is created.
Future<void> restoreReturn() async {
  final prefs = await SharedPreferences.getInstance();
  _pendingReturn = prefs.getString(_returnKey);
  await prefs.remove(_returnKey);
}

/// Re-runs redirects whenever auth changes.
class _AuthListenable extends ChangeNotifier {
  _AuthListenable(Ref ref) {
    ref.listen(authStateProvider, fireImmediately: true, (_, next) {
      if (next.value?.event == AuthChangeEvent.passwordRecovery) passwordRecovery = true;
      notifyListeners();
    });
  }
}

const _public = {'/welcome', '/sign-in', '/sign-up'};
const _guestBrowsable = ['/housing', '/market', '/events', '/services', '/food', '/study', '/wanted', '/sale', '/friday', '/people/', '/shop/']; // let visitors look around
final _needsAccount = RegExp(r'/(edit|new|mine|manage|door|order)$');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: _AuthListenable(ref),
    redirect: (context, state) {
      // Ask auth itself: a derived provider may not have updated yet when this runs.
      final user = ref.read(supabaseProvider).auth.currentUser;
      final signedIn = user != null;
      final loc = state.uri.path;
      if (passwordRecovery && signedIn) return loc == '/new-password' ? null : '/new-password';
      // Email confirmed but no name yet: finish creating the account first.
      final name = user?.userMetadata?['full_name'] ?? user?.userMetadata?['name'];
      final unfinished = signedIn && (name == null || '$name'.trim().isEmpty);
      if (unfinished) return loc == '/finish' ? null : withReturn('/finish', _public.contains(loc) ? returnPath(state.uri) : state.uri.toString());
      // New Google accounts already have a name, so ask for the campus on its own.
      final isNew = user != null && DateTime.now().difference(DateTime.parse(user.createdAt)) < const Duration(days: 1);
      if (isNew && user.userMetadata?['campus_id'] == null) {
        return loc == '/choose-campus' ? null : withReturn('/choose-campus', _public.contains(loc) ? returnPath(state.uri) : state.uri.toString());
      }
      if (loc == '/finish' || loc == '/choose-campus') return returnPath(state.uri);
      if (loc == '/' && !signedIn && state.uri.queryParameters.containsKey('error')) return '/sign-in?problem=google';
      if (signedIn && _pendingReturn != null) {
        final to = returnPath(Uri(queryParameters: {'from': _pendingReturn}));
        _pendingReturn = null;
        if (loc == '/' || _public.contains(loc)) return to;
      }
      final moved = legacyRoute(loc);
      if (moved != null) return moved;
      if (signedIn && _public.contains(loc)) return returnPath(state.uri);
      if (Env.lite && isAppOnly(loc)) return '/get-app';
      if (Env.lite && (loc == '/' || loc == '/get-app')) return null; // open to visitors on the web
      if (state.error != null) return null; // unknown page: errorBuilder
      if (!signedIn && !_public.contains(loc) && (_needsAccount.hasMatch(loc) || !_guestBrowsable.any(loc.startsWith))) {
        return withReturn('/welcome', state.uri.toString());
      }
      return null;
    },
    errorBuilder: (_, _) => const GetAppScreen(notFound: true),
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(path: '/finish', builder: (_, _) => const FinishAccountScreen()),
      GoRoute(path: '/choose-campus', builder: (_, _) => const ChooseCampusScreen()),
      GoRoute(path: '/new-password', builder: (_, _) => const NewPasswordScreen()),
      GoRoute(path: '/get-app', builder: (_, _) => const GetAppScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/housing', builder: (_, _) => const SectionGate('housing', child: HousingScreen()))]),
          StatefulShellBranch(routes: [GoRoute(path: '/market', builder: (_, _) => const SectionGate('market', child: MarketScreen()))]),
          StatefulShellBranch(routes: [GoRoute(path: '/chats', builder: (_, _) => Deferred(chat.loadLibrary, (_) => chat.ChatsScreen()))]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.ProfileScreen()))]),
        ],
      ),
      GoRoute(path: '/housing/map', builder: (_, _) => Deferred(map.loadLibrary, (_) => map.HousingMapScreen())),
      GoRoute(path: '/housing/:id/edit', builder: (_, s) => Deferred(create.loadLibrary, (_) => create.EditListingScreen(kind: ListingKind.housing, id: s.pathParameters['id']!))),
      GoRoute(path: '/market/:id/edit', builder: (_, s) => Deferred(create.loadLibrary, (_) => create.EditListingScreen(kind: ListingKind.marketplace, id: s.pathParameters['id']!))),
      GoRoute(path: '/housing/:id', builder: (_, s) => HousingDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/market/:id', builder: (_, s) => MarketDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/chats/:id', builder: (_, s) => Deferred(chat.loadLibrary, (_) => chat.ChatThreadScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/people/:id', builder: (_, s) => Deferred(person.loadLibrary, (_) => person.PublicProfileScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/shop/:link', builder: (_, s) => Deferred(person.loadLibrary, (_) => person.ShopScreen(link: s.pathParameters['link']!))),
      GoRoute(path: '/my-shop', builder: (_, _) => Deferred(shop.loadLibrary, (_) => shop.MyShopScreen())),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(path: '/saved', builder: (_, _) => const SavedScreen()),
      GoRoute(path: '/wanted', builder: (_, s) => Deferred(wanted.loadLibrary, (_) => wanted.WantedScreen(section: s.uri.queryParameters['section'], words: s.uri.queryParameters['q'] ?? ''))),
      GoRoute(path: '/wanted/new', builder: (_, s) => Deferred(ask.loadLibrary, (_) => ask.AskScreen(start: s.uri.queryParameters))),
      GoRoute(path: '/wanted/mine', builder: (_, _) => Deferred(wanted.loadLibrary, (_) => wanted.MyWantedScreen())),
      GoRoute(path: '/wanted/:id', builder: (_, s) => Deferred(wanted.loadLibrary, (_) => wanted.WantedPage(id: s.pathParameters['id']!))),
      GoRoute(path: '/sale', builder: (_, _) => Deferred(sale.loadLibrary, (_) => SectionGate('market', child: sale.SalesScreen()))),
      GoRoute(path: '/sale/new', builder: (_, _) => Deferred(sale_form.loadLibrary, (_) => SectionGate('market', posting: true, child: sale_form.MovingForm()))),
      GoRoute(path: '/sale/:id/edit', builder: (_, s) => Deferred(sale_form.loadLibrary, (_) => sale_form.EditMovingScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/sale/:id', builder: (_, s) => Deferred(sale.loadLibrary, (_) => sale.SalePage(id: s.pathParameters['id']!))),
      GoRoute(path: '/takeover/new', builder: (_, _) => Deferred(pass_on.loadLibrary, (_) => SectionGate('housing', child: pass_on.TakeoverForm()))),
      GoRoute(path: '/takeover/:id', builder: (_, s) => Deferred(takeover.loadLibrary, (_) => takeover.TakeoverPage(id: s.pathParameters['id']!))),
      GoRoute(path: '/friday', builder: (_, _) => Deferred(friday.loadLibrary, (_) => SectionGate('market', child: friday.FridayScreen()))),
      GoRoute(path: '/alerts/:id', builder: (_, s) => Deferred(wanted.loadLibrary, (_) => wanted.AlertScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/roommates', builder: (_, _) => Deferred(roommates.loadLibrary, (_) => SectionGate('roommates', child: roommates.RoommatesScreen()))),
      GoRoute(path: '/roommates/new', builder: (_, _) => Deferred(roommates.loadLibrary, (_) => SectionGate('roommates', posting: true, child: roommates.CreateRoommateScreen()))),
      GoRoute(path: '/roommates/requests', builder: (_, _) => Deferred(roommates.loadLibrary, (_) => roommates.HandshakesScreen())),
      GoRoute(path: '/roommates/:id', builder: (_, s) => Deferred(roommates.loadLibrary, (_) => roommates.RoommateDetailScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/events', builder: (_, _) => Deferred(events.loadLibrary, (_) => SectionGate('events', child: events.EventsScreen()))),
      GoRoute(path: '/events/new', builder: (_, _) => Deferred(events.loadLibrary, (_) => SectionGate('events', posting: true, child: events.CreateEventScreen()))),
      GoRoute(path: '/events/mine', builder: (_, _) => Deferred(door.loadLibrary, (_) => door.MyEventsScreen())),
      GoRoute(path: '/events/:id/manage', builder: (_, s) => Deferred(door.loadLibrary, (_) => door.ManageEventScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/events/:id/door', builder: (_, s) => Deferred(door.loadLibrary, (_) => door.DoorScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/events/:id', builder: (_, s) => Deferred(events.loadLibrary, (_) => events.EventDetailScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/tickets', builder: (_, _) => Deferred(events.loadLibrary, (_) => events.TicketsScreen())),
      GoRoute(path: '/tickets/:id', builder: (_, s) => Deferred(events.loadLibrary, (_) => events.TicketPassScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/services', builder: (_, _) => Deferred(services.loadLibrary, (_) => SectionGate('services', child: services.ServicesScreen()))),
      GoRoute(path: '/services/new', builder: (_, _) => Deferred(services.loadLibrary, (_) => SectionGate('services', posting: true, child: services.ServiceForm()))),
      GoRoute(path: '/services/:id/edit', builder: (_, s) => Deferred(services.loadLibrary, (_) => services.EditServiceScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/services/:id', builder: (_, s) => Deferred(services.loadLibrary, (_) => services.ServiceScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/food', builder: (_, _) => Deferred(food.loadLibrary, (_) => SectionGate('food', child: food.FoodScreen()))),
      GoRoute(path: '/food/mine', builder: (_, _) => Deferred(kitchen.loadLibrary, (_) => kitchen.MyKitchenScreen())),
      GoRoute(path: '/food/order', builder: (_, _) => Deferred(food.loadLibrary, (_) => food.OrderScreen())),
      GoRoute(path: '/food/:id', builder: (_, s) => Deferred(food.loadLibrary, (_) => food.KitchenScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/study', builder: (_, _) => Deferred(study.loadLibrary, (_) => SectionGate('study', child: study.StudyScreen()))),
      GoRoute(path: '/study/new', builder: (_, _) => Deferred(add_paper.loadLibrary, (_) => SectionGate('study', posting: true, child: add_paper.AddPaperScreen()))),
      GoRoute(path: '/study/saved', builder: (_, _) => Deferred(study.loadLibrary, (_) => study.SavedPapersScreen())),
      GoRoute(path: '/study/:id', builder: (_, s) => Deferred(study.loadLibrary, (_) => study.PaperScreen(id: s.pathParameters['id']!))),
      GoRoute(path: '/verification', builder: (_, _) => Deferred(verification.loadLibrary, (_) => verification.VerificationScreen())),
      GoRoute(path: '/settings', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.SettingsScreen())),
      GoRoute(path: '/settings/blocked', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.BlockedPeopleScreen())),
      GoRoute(path: '/settings/delete', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.DeleteAccountScreen())),
      GoRoute(path: '/still-available', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.StillAvailableScreen())),
      GoRoute(path: '/profile/edit', builder: (_, _) => Deferred(profile.loadLibrary, (_) => profile.EditProfileScreen())),
      GoRoute(path: '/create/housing', builder: (_, _) => Deferred(create.loadLibrary, (_) => SectionGate('housing', posting: true, child: create.CreateListingScreen(kind: ListingKind.housing)))),
      GoRoute(path: '/create/item', builder: (_, s) => Deferred(create.loadLibrary, (_) => SectionGate('market', posting: true, child: create.CreateListingScreen(kind: ListingKind.marketplace, sale: s.uri.queryParameters['sale'])))),
    ],
  );
});
