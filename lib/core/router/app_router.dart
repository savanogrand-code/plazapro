import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/role_selection_screen.dart';
import '../../features/auth/screens/sign_in_screen.dart';
import '../../features/auth/screens/sign_up_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/welcome_screen.dart';
import '../../features/auth/screens/suspended_screen.dart';
import '../../features/verification/screens/verification_screen.dart';
import '../../features/housing/repositories/housing_repository.dart';
import '../../features/housing/screens/create_listing_screen.dart';
import '../../features/housing/screens/listing_detail_screen.dart';
import '../../features/housing/housing_screen.dart';
import '../../features/housing/models/housing_listing.dart';
import '../../features/marketplace/repositories/marketplace_repository.dart';
import '../../features/marketplace/screens/create_marketplace_listing_screen.dart';
import '../../features/marketplace/screens/marketplace_detail_screen.dart';
import '../../features/marketplace/screens/marketplace_screen.dart';
import '../../features/marketplace/models/marketplace_listing.dart';
import '../../features/home/home_screen.dart';
import '../../features/map/map_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/explore/screens/explore_screen.dart';
import '../../features/favorites/screens/saved_screen.dart';
import '../../features/favorites/screens/collection_detail_screen.dart';
import '../../features/favorites/models/collection_model.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/chat/screens/chat_detail_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/create/screens/create_menu_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/roommates/screens/roommates_screen.dart';
import '../../features/roommates/screens/create_roommate_screen.dart';
import '../../features/roommates/screens/roommate_detail_screen.dart';
import '../../features/roommates/models/roommate_model.dart';
import '../../features/roommates/repositories/roommate_repository.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/events/screens/event_detail_screen.dart';
import '../../features/events/screens/create_event_screen.dart';
import '../../features/events/screens/my_tickets_screen.dart';
import '../../features/events/screens/my_hosted_events_screen.dart';
import '../../features/events/screens/manage_event_screen.dart';
import '../../features/events/models/event_model.dart';
import '../../features/events/repositories/event_repository.dart';
import '../../features/roommates/screens/my_roommates_screen.dart';
import '../../features/academics/screens/academics_screen.dart';
import '../../features/academics/screens/material_detail_screen.dart';
import '../../features/academics/screens/material_reader_screen.dart';
import '../../features/academics/screens/upload_material_screen.dart';
import '../../features/academics/models/academic_material.dart';
import '../../features/academics/repositories/academic_repository.dart';
import '../../features/profile/screens/my_listings_screen.dart';
import '../../features/profile/screens/public_profile_screen.dart';
import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/screens/admin_verifications_screen.dart';
import '../../features/admin/screens/admin_reports_screen.dart';
import '../../features/admin/screens/admin_users_screen.dart';
import '../../features/admin/screens/admin_listings_screen.dart';
import '../../features/admin/screens/admin_announcements_screen.dart';
import '../../features/admin/screens/admin_analytics_screen.dart';
import '../../features/admin/screens/admin_events_screen.dart';
import '../../features/admin/screens/admin_academics_screen.dart';
import '../../features/admin/screens/admin_roommates_screen.dart';
import '../../features/admin/screens/admin_audit_screen.dart';
import '../../features/admin/screens/admin_push_screen.dart';
import '../../features/admin/screens/admin_food_screen.dart';
import '../../features/services/screens/services_screen.dart';
import '../../features/services/screens/create_service_screen.dart';
import '../../features/services/screens/service_detail_screen.dart';
import '../../features/services/models/service_model.dart';
import '../../features/services/repositories/service_repository.dart';
import '../../features/food/screens/food_screen.dart';
import '../../features/food/screens/food_cart_screen.dart';
import '../../features/food/screens/kitchen_detail_screen.dart';
import '../../features/food/models/food_model.dart';
import '../../features/food/repositories/food_repository.dart';
import '../../features/housing/screens/edit_housing_screen.dart';
import '../../features/marketplace/screens/edit_marketplace_screen.dart';
import '../../shared/widgets/app_shell.dart';
import '../../shared/widgets/plaza_empty_state.dart';
import 'router_notifier.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

bool _isPublicRoute(String location) {
  if (location == '/welcome' ||
      location == '/signin' ||
      location == '/signup' ||
      location == '/splash' ||
      location == '/explore') {
    return true;
  }
  // Public deep link and explore routes
  if (location.startsWith('/listing/') ||
      location.startsWith('/housing') ||
      location.startsWith('/marketplace') ||
      location.startsWith('/item/') ||
      location.startsWith('/food') ||
      location.startsWith('/kitchen/') ||
      location.startsWith('/event/') ||
      location.startsWith('/events') ||
      location.startsWith('/roommate/') ||
      location.startsWith('/roommates') ||
      location.startsWith('/material/') ||
      location.startsWith('/material-reader/') ||
      location.startsWith('/academics') ||
      location.startsWith('/public-profile/') ||
      location.startsWith('/u/') ||
      location.startsWith('/service/') ||
      location.startsWith('/services') ||
      location.startsWith('/map') ||
      location.startsWith('/search')) {
    return true;
  }
  // Public profile with user ID (e.g. /profile/:id vs personal shell /profile)
  if (location.startsWith('/profile/') && location != '/profile') {
    return true;
  }
  return false;
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (context, state) {
      User? currentSessionUser;
      try {
        currentSessionUser = Supabase.instance.client.auth.currentUser;
      } catch (_) {
        currentSessionUser = null;
      }
      final user = ref.read(authUserProvider).value ?? currentSessionUser;
      final profile = ref.read(userProfileProvider).value;
      final isAuthLoading = ref.read(authUserProvider).isLoading && user == null;
      final isProfileLoading = ref.read(userProfileProvider).isLoading && profile == null;

      final isGoingToAuth =
          state.matchedLocation == '/welcome' ||
          state.matchedLocation == '/signin' ||
          state.matchedLocation == '/signup';

      final isGoingToSplash = state.matchedLocation == '/splash';
      final isGoingToRoot = state.matchedLocation == '/';

      // Only hold splash on genuine first-time uninitialized state
      if (user == null && isAuthLoading) {
        return isGoingToSplash ? null : '/splash';
      }

      if (user == null) {
        if (isGoingToRoot) return '/welcome';
        return _isPublicRoute(state.matchedLocation) ? null : '/welcome';
      }

      // If user is authenticated but profile is still loading for the very first time (no cache)
      if (profile == null && isProfileLoading) {
        return isGoingToSplash ? null : '/splash';
      }

      if (profile != null && profile.isSuspended) {
        return state.matchedLocation == '/suspended' ? null : '/suspended';
      }

      if (profile == null || profile.role == null) {
        return state.matchedLocation == '/role-selection'
            ? null
            : '/role-selection';
      }

      // Selective Verification Guard:
      // Allow unverified students to browse /home, /explore, /food, /academics, etc.
      // Strictly enforce verification when attempting to create listings or services.
      final isCreatingContent = state.matchedLocation == '/create' ||
          state.matchedLocation == '/create-listing' ||
          state.matchedLocation == '/create-marketplace-listing' ||
          state.matchedLocation == '/create-roommate' ||
          state.matchedLocation == '/create-event' ||
          state.matchedLocation == '/create-service' ||
          state.matchedLocation == '/upload-material' ||
          state.matchedLocation == '/upload-academic-material';

      if (isCreatingContent &&
          (profile.verificationStatus == 'unverified' ||
              profile.verificationStatus == 'rejected')) {
        return '/verification';
      }

      // Security Guard: Admin routes require isAdmin == true
      if (state.matchedLocation.startsWith('/admin') && !profile.isAdmin) {
        return '/home';
      }

      if (isGoingToAuth ||
          isGoingToSplash ||
          isGoingToRoot ||
          state.matchedLocation == '/role-selection') {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/suspended',
        builder: (context, state) => const SuspendedScreen(),
      ),
      GoRoute(
        path: '/signin',
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/role-selection',
        builder: (context, state) => const RoleSelectionScreen(),
      ),
      GoRoute(
        path: '/verification',
        builder: (context, state) => const VerificationScreen(),
      ),
      GoRoute(
        path: '/housing',
        builder: (context, state) {
          final category = state.uri.queryParameters['category'];
          return HousingScreen(initialCategory: category);
        },
      ),
      GoRoute(
        path: '/roommates',
        builder: (context, state) => const RoommatesScreen(),
      ),
      GoRoute(
        path: '/create-roommate',
        builder: (context, state) => const CreateRoommateScreen(),
      ),
      GoRoute(
        path: '/roommate/:id',
        builder: (context, state) {
          final extra = state.extra as RoommateRequest?;
          if (extra != null) {
            return RoommateDetailScreen(request: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<RoommateRequest?>(
                future: ref.read(roommateRepositoryProvider).getRequestById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Roommate request not found.')),
                    );
                  }
                  return RoommateDetailScreen(request: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/roommates/:id',
        builder: (context, state) {
          final extra = state.extra as RoommateRequest?;
          if (extra != null) {
            return RoommateDetailScreen(request: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<RoommateRequest?>(
                future: ref.read(roommateRepositoryProvider).getRequestById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Roommate request not found.')),
                    );
                  }
                  return RoommateDetailScreen(request: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/events',
        builder: (context, state) => const EventsScreen(),
      ),
      GoRoute(
        path: '/create-event',
        builder: (context, state) => const CreateEventScreen(),
      ),
      GoRoute(
        path: '/my-tickets',
        builder: (context, state) => const MyTicketsScreen(),
      ),
      GoRoute(
        path: '/event/:id',
        builder: (context, state) {
          final extra = state.extra as CampusEvent?;
          if (extra != null) {
            return EventDetailScreen(event: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<CampusEvent?>(
                future: ref.read(eventRepositoryProvider).getEventById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Event not found.')),
                    );
                  }
                  return EventDetailScreen(event: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/events/:id',
        builder: (context, state) {
          final extra = state.extra as CampusEvent?;
          if (extra != null) {
            return EventDetailScreen(event: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<CampusEvent?>(
                future: ref.read(eventRepositoryProvider).getEventById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Event not found.')),
                    );
                  }
                  return EventDetailScreen(event: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/my-hosted-events',
        builder: (context, state) => const MyHostedEventsScreen(),
      ),
      GoRoute(
        path: '/manage-event/:id',
        builder: (context, state) {
          final event = state.extra as CampusEvent?;
          if (event == null) {
            return const Scaffold(
              body: Center(child: Text('Event not found')),
            );
          }
          return ManageEventScreen(event: event);
        },
      ),
      GoRoute(
        path: '/my-roommates',
        builder: (context, state) => const MyRoommateRequestsScreen(),
      ),
      GoRoute(
        path: '/academics',
        builder: (context, state) => const AcademicsScreen(),
      ),
      GoRoute(
        path: '/upload-material',
        builder: (context, state) => const UploadMaterialScreen(),
      ),
      GoRoute(
        path: '/upload-academic-material',
        builder: (context, state) => const UploadMaterialScreen(),
      ),
      GoRoute(
        path: '/material/:id',
        builder: (context, state) {
          final extra = state.extra as AcademicMaterial?;
          if (extra != null) {
            return MaterialDetailScreen(material: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<AcademicMaterial?>(
                future: ref.read(academicRepositoryProvider).getMaterialById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Study material not found.')),
                    );
                  }
                  return MaterialDetailScreen(material: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/academics/:id',
        builder: (context, state) {
          final extra = state.extra as AcademicMaterial?;
          if (extra != null) {
            return MaterialDetailScreen(material: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<AcademicMaterial?>(
                future: ref.read(academicRepositoryProvider).getMaterialById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Study material not found.')),
                    );
                  }
                  return MaterialDetailScreen(material: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/material-reader/:id',
        builder: (context, state) {
          final mat = state.extra as AcademicMaterial?;
          if (mat != null) {
            return MaterialReaderScreen(material: mat);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<AcademicMaterial?>(
                future: ref.read(academicRepositoryProvider).getMaterialById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(
                        leading: IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                          onPressed: () => context.canPop() ? context.pop() : context.go('/academics'),
                        ),
                        title: const Text('Document Reader'),
                      ),
                      body: Center(
                        child: PlazaEmptyState(
                          icon: Icons.menu_book_rounded,
                          title: 'Document Not Found',
                          subtitle: 'This academic material may have been archived or removed.',
                          actionLabel: 'Return to Academics',
                          onAction: () => context.go('/academics'),
                        ),
                      ),
                    );
                  }
                  return MaterialReaderScreen(material: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/create-listing',
        builder: (context, state) => const CreateListingScreen(),
      ),
      GoRoute(
        path: '/listing/:id',
        builder: (context, state) {
          final extra = state.extra as HousingListing?;
          if (extra != null) {
            return ListingDetailScreen(listing: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<HousingListing>(
                future: ref.read(housingRepositoryProvider).getListingById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Lodge listing not found or has been removed.')),
                    );
                  }
                  return ListingDetailScreen(listing: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/housing/:id',
        builder: (context, state) {
          final extra = state.extra as HousingListing?;
          if (extra != null) {
            return ListingDetailScreen(listing: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<HousingListing>(
                future: ref.read(housingRepositoryProvider).getListingById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Lodge listing not found or has been removed.')),
                    );
                  }
                  return ListingDetailScreen(listing: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/create',
        name: 'create',
        builder: (context, state) => const CreateMenuScreen(),
      ),
      GoRoute(
        path: '/create-marketplace-listing',
        name: 'create-marketplace-listing',
        builder: (context, state) => const CreateMarketplaceListingScreen(),
      ),
      GoRoute(
        path: '/admin',
        name: 'admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin/verifications',
        name: 'admin-verifications',
        builder: (context, state) => const AdminVerificationsScreen(),
      ),
      GoRoute(
        path: '/admin/reports',
        name: 'admin-reports',
        builder: (context, state) => const AdminReportsScreen(),
      ),
      GoRoute(
        path: '/admin/users',
        name: 'admin-users',
        builder: (context, state) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: '/admin/listings',
        name: 'admin-listings',
        builder: (context, state) => const AdminListingsScreen(),
      ),
      GoRoute(
        path: '/admin/announcements',
        name: 'admin-announcements',
        builder: (context, state) => const AdminAnnouncementsScreen(),
      ),
      GoRoute(
        path: '/admin/analytics',
        name: 'admin-analytics',
        builder: (context, state) => const AdminAnalyticsScreen(),
      ),
      GoRoute(
        path: '/admin/events',
        name: 'admin-events',
        builder: (context, state) => const AdminEventsScreen(),
      ),
      GoRoute(
        path: '/admin/academics',
        name: 'admin-academics',
        builder: (context, state) => const AdminAcademicsScreen(),
      ),
      GoRoute(
        path: '/admin/roommates',
        name: 'admin-roommates',
        builder: (context, state) => const AdminRoommatesScreen(),
      ),
      GoRoute(
        path: '/admin/audit',
        name: 'admin-audit',
        builder: (context, state) => const AdminAuditScreen(),
      ),
      GoRoute(
        path: '/admin/push',
        name: 'admin-push',
        builder: (context, state) => const AdminPushScreen(),
      ),
      GoRoute(
        path: '/marketplace',
        builder: (context, state) => const MarketplaceScreen(),
      ),
      GoRoute(
        path: '/marketplace/:id',
        builder: (context, state) {
          final extra = state.extra as MarketplaceListing?;
          if (extra != null) {
            return MarketplaceDetailScreen(listing: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<MarketplaceListing?>(
                future: ref.read(marketplaceRepositoryProvider).getListingById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Marketplace item not found or has been sold.')),
                    );
                  }
                  return MarketplaceDetailScreen(listing: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/item/:id',
        builder: (context, state) {
          final extra = state.extra as MarketplaceListing?;
          if (extra != null) {
            return MarketplaceDetailScreen(listing: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<MarketplaceListing?>(
                future: ref.read(marketplaceRepositoryProvider).getListingById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Marketplace item not found or has been sold.')),
                    );
                  }
                  return MarketplaceDetailScreen(listing: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final title = state.extra as String? ?? 'Chat';
          return ChatDetailScreen(conversationId: id, title: title);
        },
      ),
      GoRoute(
        path: '/map',
        name: 'map',
        builder: (context, state) => const MapScreen(),
      ),
      GoRoute(
        path: '/search',
        name: 'search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/collection/:id',
        name: 'collection-detail',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final collection = state.extra as SavedCollection?;
          final id = state.pathParameters['id'] ?? '';
          if (collection != null) {
            return CollectionDetailScreen(collection: collection);
          }
          final fallback = SavedCollection(
            id: id,
            name: 'Saved Collection',
            userId: '',
            createdAt: DateTime.now(),
          );
          return CollectionDetailScreen(collection: fallback);
        },
      ),
      GoRoute(
        path: '/edit-profile',
        name: 'edit-profile',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/profile-settings',
        name: 'settings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/my-listings',
        name: 'my-listings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const MyListingsScreen(),
      ),
      GoRoute(
        path: '/public-profile/:id',
        name: 'public-profile',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return PublicProfileScreen(userId: id);
        },
      ),
      GoRoute(
        path: '/profile/:id',
        name: 'profile-view',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return PublicProfileScreen(userId: id);
        },
      ),
      GoRoute(
        path: '/u/:id',
        name: 'user-public-profile',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return PublicProfileScreen(userId: id);
        },
      ),
      GoRoute(
        path: '/services',
        name: 'services',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ServicesScreen(),
      ),
      GoRoute(
        path: '/create-service',
        name: 'create-service',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const CreateServiceScreen(),
      ),
      GoRoute(
        path: '/service/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as CampusService?;
          if (extra != null) {
            return ServiceDetailScreen(service: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<CampusService?>(
                future: ref.read(serviceRepositoryProvider).getServiceById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Campus service not found.')),
                    );
                  }
                  return ServiceDetailScreen(service: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/services/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as CampusService?;
          if (extra != null) {
            return ServiceDetailScreen(service: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<CampusService?>(
                future: ref.read(serviceRepositoryProvider).getServiceById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Campus service not found.')),
                    );
                  }
                  return ServiceDetailScreen(service: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/food',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FoodScreen(),
      ),
      GoRoute(
        path: '/food-cart',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FoodCartScreen(),
      ),
      GoRoute(
        path: '/food/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as KitchenChef?;
          if (extra != null) {
            return KitchenDetailScreen(chef: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<KitchenChef?>(
                future: ref.read(foodRepositoryProvider).getChefById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Campus kitchen or chef not found.')),
                    );
                  }
                  return KitchenDetailScreen(chef: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/kitchen/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as KitchenChef?;
          if (extra != null) {
            return KitchenDetailScreen(chef: extra);
          }
          final id = state.pathParameters['id'] ?? '';
          return Consumer(
            builder: (context, ref, _) {
              return FutureBuilder<KitchenChef?>(
                future: ref.read(foodRepositoryProvider).getChefById(id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Campus kitchen or chef not found.')),
                    );
                  }
                  return KitchenDetailScreen(chef: snapshot.data!);
                },
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/edit-housing',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final listing = state.extra as HousingListing?;
          if (listing == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Listing data not found')),
            );
          }
          return EditHousingScreen(listing: listing);
        },
      ),
      GoRoute(
        path: '/edit-marketplace',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final listing = state.extra as MarketplaceListing?;
          if (listing == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const Center(child: Text('Marketplace listing not found')),
            );
          }
          return EditMarketplaceScreen(listing: listing);
        },
      ),
      GoRoute(
        path: '/admin/food',
        name: 'admin-food',
        builder: (context, state) => const AdminFoodScreen(),
      ),
      GoRoute(
        path: '/saved',
        name: 'saved',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SavedScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                name: 'explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chat',
                name: 'chat',
                builder: (context, state) => const ChatScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(
        title: const Text('Page Not Found'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.explore_off_rounded, size: 64, color: Colors.orange),
              const SizedBox(height: 16),
              const Text(
                'Page or Route Not Found',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Path: ${state.uri.path}',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.home_rounded),
                label: const Text('Return to Plaza Home'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
});
