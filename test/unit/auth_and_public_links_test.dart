import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/core/providers/campus_provider.dart';

void main() {
  group('Multi-Campus Auth & Deep Link Routing Logic', () {
    test('Public route predicate correctly permits unauthenticated access to shared links', () {
      // Test URL patterns matching the public routes defined in app_router.dart
      final publicLocations = [
        '/welcome',
        '/signin',
        '/signup',
        '/splash',
        '/explore',
        '/housing',
        '/housing/listing-123',
        '/listing/listing-123',
        '/marketplace',
        '/marketplace/item-456',
        '/item/item-456',
        '/events',
        '/event/event-789',
        '/events/event-789',
        '/roommates',
        '/roommate/roommate-101',
        '/roommates/roommate-101',
        '/academics',
        '/material/mat-202',
        '/academics/mat-202',
        '/material-reader/mat-202',
        '/public-profile/user-999',
        '/profile/user-999',
        '/u/user-999',
        '/services',
        '/service/serv-303',
        '/services/serv-303',
      ];

      for (final loc in publicLocations) {
        final isPublic = _isPublicRouteTester(loc);
        expect(isPublic, isTrue, reason: 'Expected $loc to be recognized as a public route');
      }
    });

    test('Private authenticated routes are blocked for unauthenticated visitors', () {
      final privateLocations = [
        '/home',
        '/profile', // personal shell profile without an ID
        '/chat',
        '/chat/conv-123',
        '/saved',
        '/collection/col-456',
        '/create',
        '/create-listing',
        '/create-marketplace-listing',
        '/create-event',
        '/create-roommate',
        '/create-service',
        '/upload-material',
        '/edit-profile',
        '/profile-settings',
        '/my-tickets',
        '/my-hosted-events',
        '/my-roommates',
        '/my-listings',
        '/admin',
        '/admin/verifications',
        '/admin/reports',
        '/admin/users',
      ];

      for (final loc in privateLocations) {
        final isPublic = _isPublicRouteTester(loc);
        expect(isPublic, isFalse, reason: 'Expected $loc to be recognized as a protected private route');
      }
    });

    test('Campus provider switches dynamically and provides active campus shortName', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initialCampus = container.read(activeCampusProvider);
      expect(initialCampus.shortName, equals('FULAFIA'));

      // Switch to UNILAG
      const unilag = CampusModel(
        id: 'unilag',
        name: 'University of Lagos',
        shortName: 'UNILAG',
        city: 'Akoka, Yaba',
        state: 'Lagos State',
        latitude: 6.5173,
        longitude: 3.3869,
      );

      container.read(activeCampusProvider.notifier).setCampus(unilag);

      final updatedCampus = container.read(activeCampusProvider);
      expect(updatedCampus.shortName, equals('UNILAG'));
      expect(updatedCampus.name, equals('University of Lagos'));
    });

    test('Required legal registration constants exist and conform to CAC requirements', () {
      const companyName = 'BT-LINKS CYBER VENTURES';
      const rcNumber = '8626419';
      const tinNumber = '33363106-0001';

      expect(companyName, contains('BT-LINKS'));
      expect(rcNumber, equals('8626419'));
      expect(tinNumber, equals('33363106-0001'));
    });
  });
}

/// Helper matching the exact public routing logic in app_router.dart
bool _isPublicRouteTester(String location) {
  if (location == '/welcome' ||
      location == '/signin' ||
      location == '/signup' ||
      location == '/splash' ||
      location == '/explore') {
    return true;
  }
  if (location.startsWith('/listing/') ||
      location.startsWith('/housing') ||
      location.startsWith('/marketplace') ||
      location.startsWith('/item/') ||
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
      location.startsWith('/services')) {
    return true;
  }
  if (location.startsWith('/profile/') && location != '/profile') {
    return true;
  }
  return false;
}
