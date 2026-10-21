import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/features/housing/models/housing_listing.dart';
import 'package:plaza/features/marketplace/models/marketplace_listing.dart';
import 'package:plaza/features/map/map_screen.dart';

void main() {
  group('Multi-Campus Navigation, Explore & Map Radar Tests', () {
    test('HousingListing supports campus_id serialization and default fallback', () {
      final now = DateTime.now();
      
      // Default fallback test
      final defaultListing = HousingListing(
        id: 'hsg_default_01',
        ownerId: 'owner_123',
        title: 'Single Room at Lafia Gate',
        rentAmount: 85000,
        category: 'Single Room',
        createdAt: now,
        updatedAt: now,
      );
      expect(defaultListing.campusId, 'fulafia');

      final defaultJson = defaultListing.toJson();
      expect(defaultJson['campus_id'], 'fulafia');

      // Custom campus ID serialization test
      final unilagListing = HousingListing(
        id: 'hsg_unilag_01',
        ownerId: 'owner_456',
        campusId: 'unilag',
        title: 'Akoka Self-Contain Flat',
        rentAmount: 350000,
        category: 'Self Contain',
        createdAt: now,
        updatedAt: now,
      );
      expect(unilagListing.campusId, 'unilag');

      final unilagJson = unilagListing.toJson();
      expect(unilagJson['campus_id'], 'unilag');

      final deserialized = HousingListing.fromJson(unilagJson);
      expect(deserialized.id, 'hsg_unilag_01');
      expect(deserialized.campusId, 'unilag');
      expect(deserialized.title, 'Akoka Self-Contain Flat');
      expect(deserialized.rentAmount, 350000);
    });

    test('MarketplaceListing supports campus_id serialization and default fallback', () {
      final now = DateTime.now();

      final defaultItem = MarketplaceListing(
        id: 'mkt_default_01',
        sellerId: 'student_123',
        title: 'Engineering Mathematics Textbook',
        price: 4500,
        condition: 'like_new',
        category: 'Textbooks',
        createdAt: now,
      );
      expect(defaultItem.campusId, 'fulafia');
      expect(defaultItem.toJson()['campus_id'], 'fulafia');

      final unibenItem = MarketplaceListing(
        id: 'mkt_uniben_01',
        sellerId: 'student_999',
        campusId: 'uniben',
        title: 'Scientific Calculator fx-991EX',
        price: 12000,
        condition: 'new',
        category: 'Electronics',
        createdAt: now,
      );
      expect(unibenItem.campusId, 'uniben');

      final json = unibenItem.toJson();
      expect(json['campus_id'], 'uniben');

      final deserialized = MarketplaceListing.fromJson(json);
      expect(deserialized.id, 'mkt_uniben_01');
      expect(deserialized.campusId, 'uniben');
      expect(deserialized.title, 'Scientific Calculator fx-991EX');
      expect(deserialized.price, 12000);
    });

    test('CampusConfig retrieves correct safe meetup spots per campus', () {
      final fulafiaSpots = CampusConfig.getMeetupSpotsForCampus(CampusModel.fulafia);
      expect(fulafiaSpots.length, greaterThanOrEqualTo(4));
      expect(fulafiaSpots, contains('Main Library Gate'));
      expect(fulafiaSpots, contains('Senate Building'));

      final unilagSpots = CampusConfig.getMeetupSpotsForCampus(CampusModel.unilag);
      expect(unilagSpots.length, greaterThanOrEqualTo(4));
      expect(unilagSpots, contains('UNILAG Lagoon Front'));
      expect(unilagSpots, contains('New Hall'));

      final unibenSpots = CampusConfig.getMeetupSpotsForCampus(CampusModel.uniben);
      expect(unibenSpots, contains('Ugbowo Main Gate'));
      expect(unibenSpots, contains('June 12 Building'));
    });

    test('CampusMeetupPoint represents verified safe trading landmark coordinates', () {
      const point = CampusMeetupPoint(
        id: 'spot_fulafia_0',
        name: 'Main Library Gate',
        position: LatLng(8.5095, 8.5227),
        campusName: 'FULAFIA',
      );

      expect(point.id, 'spot_fulafia_0');
      expect(point.name, 'Main Library Gate');
      expect(point.campusName, 'FULAFIA');
      expect(point.position.latitude, closeTo(8.5095, 0.001));
      expect(point.position.longitude, closeTo(8.5227, 0.001));
    });

    test('Multi-campus radar listings accurately filter by active campus', () {
      final now = DateTime.now();

      final listings = [
        HousingListing(
          id: 'h1',
          ownerId: 'o1',
          campusId: 'fulafia',
          title: 'Hostel A',
          category: 'Single',
          rentAmount: 90000,
          latitude: 8.51,
          longitude: 8.52,
          createdAt: now,
          updatedAt: now,
        ),
        HousingListing(
          id: 'h2',
          ownerId: 'o2',
          campusId: 'unilag',
          title: 'Hostel B',
          category: 'Flat',
          rentAmount: 300000,
          latitude: 6.51,
          longitude: 3.38,
          createdAt: now,
          updatedAt: now,
        ),
        HousingListing(
          id: 'h3',
          ownerId: 'o3',
          campusId: 'fulafia',
          title: 'Hostel C',
          category: 'Self-contain',
          rentAmount: 110000,
          latitude: 8.50,
          longitude: 8.53,
          createdAt: now,
          updatedAt: now,
        ),
      ];

      // Filter by FULAFIA
      final fulafiaListings = listings.where((item) => item.campusId == 'fulafia').toList();
      expect(fulafiaListings.length, 2);
      expect(fulafiaListings.map((e) => e.id), containsAll(['h1', 'h3']));

      // Filter by UNILAG
      final unilagListings = listings.where((item) => item.campusId == 'unilag').toList();
      expect(unilagListings.length, 1);
      expect(unilagListings.first.id, 'h2');
    });
  });
}
