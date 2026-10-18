import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/models/payment_model.dart';
import 'package:plaza/core/services/paystack_service.dart';
import 'package:plaza/features/housing/models/housing_listing.dart';
import 'package:plaza/features/marketplace/models/marketplace_listing.dart';
import 'package:plaza/features/monetization/widgets/boost_listing_bottom_sheet.dart';

void main() {
  group('Payment & Monetization Models and Services', () {
    test('PaymentRecord JSON serialization and deserialization roundtrip', () {
      final now = DateTime.now();
      final record = PaymentRecord(
        id: 'pay_rec_001',
        userId: 'usr_test_student',
        reference: 'PLZ_EVENT_TICKET_1729000000_ABC',
        amount: 2500,
        purpose: 'event_ticket',
        metadata: {
          'event_id': 'evt_tech_fest_2026',
          'ticket_type': 'vip',
        },
        status: 'success',
        channel: 'card',
        paidAt: now,
        createdAt: now,
      );

      final json = record.toJson();
      expect(json['id'], 'pay_rec_001');
      expect(json['user_id'], 'usr_test_student');
      expect(json['reference'], 'PLZ_EVENT_TICKET_1729000000_ABC');
      expect(json['amount'], 2500);
      expect(json['purpose'], 'event_ticket');
      expect(json['status'], 'success');
      expect(json['channel'], 'card');

      final deserialized = PaymentRecord.fromJson(json);
      expect(deserialized.id, record.id);
      expect(deserialized.userId, record.userId);
      expect(deserialized.reference, record.reference);
      expect(deserialized.amount, record.amount);
      expect(deserialized.purpose, record.purpose);
      expect(deserialized.status, 'success');
      expect(deserialized.channel, 'card');
      expect(deserialized.metadata['event_id'], 'evt_tech_fest_2026');
    });

    test('PaystackService graceful mock fallback when uninitialized', () async {
      final service = PaystackService(null);

      // Test initializePayment fallback
      final initResult = await service.initializePayment(
        amount: 1000,
        purpose: 'listing_bump',
        email: 'student@fulafia.edu.ng',
        metadata: {'listing_id': 'listing_123'},
      );

      expect(initResult.isSuccess, isTrue);
      expect(initResult.reference, isNotNull);
      expect(initResult.reference, startsWith('PLZ_MOCK_'));
      expect(initResult.authorizationUrl, contains('checkout.paystack.com/mock/'));

      // Test verifyPayment fallback
      final verifyResult = await service.verifyPayment(initResult.reference!);
      expect(verifyResult.isSuccess, isTrue);
      expect(verifyResult.status, 'success');
      expect(verifyResult.reference, initResult.reference);
      expect(verifyResult.channel, 'card');
    });

    test('PaystackVerifyResult parses ticket and listing payloads accurately', () {
      final result = PaystackVerifyResult(
        isSuccess: true,
        status: 'success',
        reference: 'PLZ_EVT_123456',
        amount: 5000,
        ticket: {
          'id': 'tkt_001',
          'event_id': 'evt_001',
          'event_title': 'Annual Dinner & Gala',
          'venue': 'Multipurpose Hall',
          'ticket_type': 'vip',
          'price_paid': 5000,
          'ticket_code': 'PLZ-EVT-8899',
          'status': 'valid',
        },
        listing: {
          'id': 'list_001',
          'is_featured': true,
          'featured_until': '2026-11-01T00:00:00Z',
        },
      );

      expect(result.isSuccess, isTrue);
      expect(result.ticket, isNotNull);
      expect(result.ticket?['ticket_code'], 'PLZ-EVT-8899');
      expect(result.ticket?['price_paid'], 5000);
      expect(result.listing?['is_featured'], isTrue);
    });

    test('Boost tiers structure and pricing conform to specification', () {
      expect(kBoostTiers.length, 3);

      final tier1 = kBoostTiers[0];
      expect(tier1.days, 3);
      expect(tier1.price, 500);

      final tier2 = kBoostTiers[1];
      expect(tier2.days, 7);
      expect(tier2.price, 1000);

      final tier3 = kBoostTiers[2];
      expect(tier3.days, 14);
      expect(tier3.price, 1800);
    });

    test('HousingListing isFeatured and bumpedAt JSON serialization', () {
      final now = DateTime.now();
      final listing = HousingListing(
        id: 'hsg_test_1',
        ownerId: 'owner_1',
        title: 'Modern Single Room near Campus Gate',
        rentAmount: 120000,
        rentPeriod: 'per session',
        category: 'Single Room',
        address: 'Opposite Campus Second Gate',
        latitude: 8.5,
        longitude: 8.5,
        photos: ['https://res.cloudinary.com/plazapro/image/upload/v1/housing/room1.jpg'],
        amenities: ['Water', 'Light'],
        isVerified: true,
        createdAt: now,
        updatedAt: now,
        isFeatured: true,
        featuredUntil: now.add(const Duration(days: 7)),
        bumpedAt: now,
      );

      final json = listing.toJson();
      expect(json['is_featured'], isTrue);
      expect(json['featured_until'], isNotNull);
      expect(json['bumped_at'], isNotNull);

      final parsed = HousingListing.fromJson(json);
      expect(parsed.isFeatured, isTrue);
      expect(parsed.featuredUntil, isNotNull);
      expect(parsed.bumpedAt, isNotNull);
    });

    test('MarketplaceListing isFeatured and bumpedAt JSON serialization', () {
      final now = DateTime.now();
      final item = MarketplaceListing(
        id: 'mkt_test_1',
        sellerId: 'seller_1',
        title: 'Engineering Textbook 3rd Edition',
        price: 4500,
        category: 'Textbooks',
        condition: 'like_new',
        photos: ['https://res.cloudinary.com/plazapro/image/upload/v1/marketplace/book.jpg'],
        isFeatured: true,
        featuredUntil: now.add(const Duration(days: 3)),
        bumpedAt: now,
        createdAt: now,
      );

      final json = item.toJson();
      expect(json['is_featured'], isTrue);
      expect(json['featured_until'], isNotNull);
      expect(json['bumped_at'], isNotNull);

      final parsed = MarketplaceListing.fromJson(json);
      expect(parsed.isFeatured, isTrue);
      expect(parsed.featuredUntil, isNotNull);
      expect(parsed.bumpedAt, isNotNull);
    });
  });
}
