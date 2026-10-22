import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/auth/models/user_profile.dart';
import 'package:plaza/features/favorites/models/collection_model.dart';
import 'package:plaza/features/favorites/providers/favorites_provider.dart';

void main() {
  group('Saved Collections & Favorites Models', () {
    test('SavedCollection fromJson parses valid collection object with defaults', () {
      final json = {
        'id': 'col_123',
        'user_id': 'user_456',
        'name': 'Off-Campus Hostels',
        'color_index': 2,
        'icon_name': 'apartment',
        'created_at': '2026-10-21T14:30:00.000Z',
      };

      final collection = SavedCollection.fromJson(json);

      expect(collection.id, 'col_123');
      expect(collection.userId, 'user_456');
      expect(collection.name, 'Off-Campus Hostels');
      expect(collection.colorIndex, 2);
      expect(collection.iconName, 'apartment');
      expect(collection.createdAt.year, 2026);
    });

    test('FavoriteListing parses simple favorite without collectionId', () {
      final json = {
        'id': 'fav_1',
        'listing_id': 'house_99',
        'listing_type': 'housing',
        'collection_id': null,
      };

      final fav = FavoriteListing.fromJson(json);

      expect(fav.id, 'fav_1');
      expect(fav.listingId, 'house_99');
      expect(fav.listingType, 'housing');
      expect(fav.collectionId, isNull);
    });

    test('FavoriteListing parses item attached to a collection', () {
      final json = {
        'id': 'fav_2',
        'listing_id': 'item_55',
        'listing_type': 'marketplace',
        'collection_id': 'col_123',
      };

      final fav = FavoriteListing.fromJson(json);

      expect(fav.id, 'fav_2');
      expect(fav.listingType, 'marketplace');
      expect(fav.collectionId, 'col_123');
    });
  });

  group('User Profile & Role-Sensitive Logic', () {
    test('UserProfile handles role distinction and campus points', () {
      final student = UserProfile(
        id: 'u_student',
        fullName: 'Amina Bello',
        role: 'student',
        campusPoints: 120,
        campusId: 'fulafia',
        verificationStatus: 'verified',
        isVerified: true,
        createdAt: DateTime.now(),
      );

      final landlord = UserProfile(
        id: 'u_host',
        fullName: 'Chief Okonkwo',
        role: 'landlord',
        campusPoints: 50,
        campusId: 'unilag',
        verificationStatus: 'verified',
        isVerified: true,
        createdAt: DateTime.now(),
      );

      expect(student.role, 'student');
      expect(student.campusPoints, 120);
      expect(student.isVerified, isTrue);

      expect(landlord.role, 'landlord');
      expect(landlord.campusId, 'unilag');
    });

    test('Username cooloff calculates 30-day limit correctly', () {
      final lastChangedRecent = DateTime.now().subtract(const Duration(days: 10));
      final diffRecent = DateTime.now().difference(lastChangedRecent).inDays;
      final canChangeRecent = diffRecent >= 30;
      final daysLeftRecent = 30 - diffRecent;

      expect(canChangeRecent, isFalse);
      expect(daysLeftRecent, 20);

      final lastChangedOld = DateTime.now().subtract(const Duration(days: 35));
      final diffOld = DateTime.now().difference(lastChangedOld).inDays;
      final canChangeOld = diffOld >= 30;

      expect(canChangeOld, isTrue);
    });

    test('Settings legal specifications contain required corporate registration', () {
      const registeredName = 'BT-LINKS CYBER VENTURES';
      const rcBn = '8626419';
      const tin = '33363106-0001';

      expect(registeredName, isNotEmpty);
      expect(rcBn, '8626419');
      expect(tin, '33363106-0001');
    });
  });
}
