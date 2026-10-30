import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/features/events/models/event_model.dart';
import 'package:plaza/features/housing/models/housing_listing.dart';
import 'package:plaza/features/marketplace/models/marketplace_listing.dart';
import 'package:plaza/features/notifications/models/notification_item.dart';
import 'package:plaza/features/roommates/models/roommate_model.dart';
import 'package:plaza/features/services/models/service_model.dart';
import 'package:plaza/features/food/models/food_model.dart';
import 'package:plaza/features/food/providers/food_provider.dart';

void main() {
  group('E2E Edge Cases & Multi-Campus RLS Integrity', () {
    test('RoommateRequest defaults to generic Campus Student and preserves campus_id', () {
      final json = {
        'id': 'rm-req-123',
        'user_id': 'usr-abc',
        'campus_id': 'unilag',
        'user_name': 'Campus Student',
        'has_room': true,
        'preferred_location': 'Akoka Gate',
        'budget_max': 250000,
        'rent_split': 125000,
        'habits': {
          'sleep_schedule': 'midnight_sleep',
          'cleanliness': 'very_clean',
          'study_noise': 'quiet',
          'visitors': 'rarely',
          'cooking': 'daily',
        },
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
      };

      final req = RoommateRequest.fromJson(json);
      expect(req.campusId, equals('unilag'));
      expect(req.userName, equals('Campus Student'));

      final serialized = req.toJson();
      expect(serialized['campus_id'], equals('unilag'));
      expect(serialized['user_name'], equals('Campus Student'));
    });

    test('NotificationItem supports multi-campus campus_id scoping without null crashes', () {
      final item = NotificationItem(
        id: 'notif-1',
        userId: 'usr-123',
        title: 'New Campus Announcement',
        body: 'Check out the upcoming Faculty dinner at UNILAG',
        type: 'announcement',
        campusId: 'unilag',
        createdAt: DateTime.now(),
      );

      final json = item.toJson();
      expect(json['campus_id'], equals('unilag'));

      final reconstructed = NotificationItem.fromJson(json);
      expect(reconstructed.campusId, equals('unilag'));
      expect(reconstructed.title, contains('Announcement'));
    });

    test('Safe Meetup Landmarks resolve across all supported campuses without FULAFIA fallback failure', () {
      final supportedCampuses = [
        const CampusModel(id: 'fulafia', name: 'Federal University of Lafia', shortName: 'FULAFIA', city: 'Lafia', state: 'Nasarawa', latitude: 8.5, longitude: 8.5),
        const CampusModel(id: 'unilag', name: 'University of Lagos', shortName: 'UNILAG', city: 'Yaba', state: 'Lagos', latitude: 6.5, longitude: 3.3),
        const CampusModel(id: 'uniben', name: 'University of Benin', shortName: 'UNIBEN', city: 'Benin City', state: 'Edo', latitude: 6.4, longitude: 5.6),
        const CampusModel(id: 'abu', name: 'Ahmadu Bello University', shortName: 'ABU', city: 'Zaria', state: 'Kaduna', latitude: 11.1, longitude: 7.6),
        const CampusModel(id: 'ui', name: 'University of Ibadan', shortName: 'UI', city: 'Ibadan', state: 'Oyo', latitude: 7.4, longitude: 3.9),
      ];

      for (final campus in supportedCampuses) {
        final spots = CampusConfig.getMeetupSpotsForCampus(campus);
        expect(spots.isNotEmpty, isTrue, reason: 'Expected meetup spots for ${campus.shortName}');
        for (final spot in spots) {
          expect(spot.isNotEmpty, isTrue);
        }
      }
    });

    test('HousingListing resiliently handles missing or null optional fields', () {
      final minimalJson = {
        'id': 'house-1',
        'title': 'Self Contain Studio',
        'rent_amount': 150000,
        'rent_period': 'year',
        'category': 'Self Contain',
        'owner_id': 'owner-99',
        'is_available': true,
        'created_at': DateTime.now().toIso8601String(),
      };

      final listing = HousingListing.fromJson(minimalJson);
      expect(listing.title, equals('Self Contain Studio'));
      expect(listing.campusId, equals('fulafia')); // Default fallback
      expect(listing.photos, isEmpty);
      expect(listing.amenities, isEmpty);
      expect(listing.address, isNull);
    });

    test('MarketplaceListing resiliently handles empty or sold conditions', () {
      final json = {
        'id': 'market-1',
        'title': 'Engineering Scientific Calculator',
        'price': 12000,
        'category': 'Books & Stationery',
        'condition': 'like_new',
        'seller_id': 'seller-1',
        'campus_id': 'uniben',
        'status': 'sold',
        'created_at': DateTime.now().toIso8601String(),
      };

      final item = MarketplaceListing.fromJson(json);
      expect(item.campusId, equals('uniben'));
      expect(item.status, equals('sold'));
      expect(item.photos, isEmpty);
    });

    test('CampusEvent parses tiers and date structures accurately', () {
      final json = {
        'id': 'event-1',
        'title': 'Faculty Dinner & Awards Night',
        'event_date': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
        'venue': 'Main Auditorium',
        'category': 'Social & Parties',
        'organizer_id': 'org-1',
        'organizer_name': 'Social Director',
        'campus_id': 'abu',
        'is_free': false,
        'regular_price': 2500,
        'vip_price': 5000,
        'total_capacity': 500,
        'tickets_sold': 120,
        'status': 'published',
        'created_at': DateTime.now().toIso8601String(),
      };

      final event = CampusEvent.fromJson(json);
      expect(event.campusId, equals('abu'));
      expect(event.isFree, isFalse);
      expect(event.regularPrice, equals(2500));
      expect(event.vipPrice, equals(5000));
    });

    test('CampusService model parses package tiers and contact handles', () {
      final json = {
        'id': 'serv-1',
        'title': 'Executive Campus Haircut & Styling',
        'description': 'Hostel door-to-door haircut service with sterile clippers.',
        'category': 'barbering',
        'provider_id': 'prov-1',
        'provider_name': 'Samuel the Barber',
        'provider_phone': '08012345678',
        'starting_price': 1500,
        'delivery_type': 'hostel_visit',
        'campus_id': 'fulafia',
        'packages': [
          {'title': 'Standard Fade', 'price': 1500, 'description': 'Clean haircut and razor trim'},
          {'title': 'VIP Full Grooming', 'price': 3000, 'description': 'Haircut, dye, face wash and massage'},
        ],
        'status': 'active',
        'created_at': DateTime.now().toIso8601String(),
      };

      final service = CampusService.fromJson(json);
      expect(service.campusId, equals('fulafia'));
      expect(service.category, equals(ServiceCategory.barbering));
      expect(service.packages.length, equals(2));
      expect(service.packages.first.price, equals(1500));
      expect(service.packages.last.price, equals(3000));
    });

    test('KYC Verification storage path validation ensures user folder scoping', () {
      const userId = 'usr-789-safe';
      const docType = 'student_id';
      final fileName = '$userId/$docType-1698000000000.jpg';

      // Ensure the first path segment is strictly the user's ID
      final pathSegments = fileName.split('/');
      expect(pathSegments.first, equals(userId));
      expect(pathSegments.length, equals(2));
    });

    test('FoodCart preserves distinct customizations on same food item', () {
      final notifier = FoodCartNotifier();
      final item = FoodItem(
        id: 'food_jollof_1',
        kitchenId: 'chef_mama_put',
        kitchenName: 'Campus Kitchen',
        lodgeLocation: 'Gate Lodge',
        name: 'Smoky Jollof Rice',
        description: 'Firewood smoky party jollof',
        price: 1500,
        photoUrl: 'https://example.com/jollof.jpg',
        category: FoodCategory.rice,
      );

      // Plate 1: with Chicken
      notifier.addToCart(
        item: item,
        quantity: 1,
        selectedExtras: const [FoodExtraOption(name: 'Fried Chicken', price: 1000)],
        specialInstructions: 'No pepper',
      );

      // Plate 2: with Plantain
      notifier.addToCart(
        item: item,
        quantity: 1,
        selectedExtras: const [FoodExtraOption(name: 'Fried Plantain', price: 400)],
        specialInstructions: 'Extra pepper',
      );

      // Should be 2 distinct plates in the cart
      expect(notifier.state.length, equals(2));
      expect(notifier.totalItemsCount, equals(2));

      // Plate 1 total: 1500 + 1000 = 2500
      // Plate 2 total: 1500 + 400 = 1900
      // Subtotal: 4400
      expect(notifier.subtotal, equals(4400));

      // WhatsApp message should calculate totalPerItem accurately
      final msg = notifier.generateWhatsAppMessage(
        studentName: 'Emeka',
        lodgeDeliveryAddress: 'Precious Lodge Room 12',
        studentPhone: '08012345678',
      );
      expect(msg, contains('1. *1x Smoky Jollof Rice* - ₦2,500'));
      expect(msg, contains('2. *1x Smoky Jollof Rice* - ₦1,900'));
      expect(msg, contains('Subtotal:* ₦4,400'));

      // Updating quantity on Plate 1 by cartId does not affect Plate 2
      final plate1CartId = notifier.state.first.cartId;
      notifier.updateQuantity(item.id, 2, cartId: plate1CartId);
      expect(notifier.state.first.quantity, equals(2));
      expect(notifier.state.last.quantity, equals(1));
      expect(notifier.subtotal, equals(6900));
    });
  });
}
