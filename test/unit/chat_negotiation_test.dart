import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/features/chat/models/chat_model.dart';
import 'package:plaza/features/chat/models/offer_model.dart';

void main() {
  group('Campus Meetup Landmarks Resolution', () {
    test('CampusConfig resolves safe meetup spots for FULAFIA', () {
      final fulafia = CampusModel.fulafia;
      final spots = CampusConfig.getMeetupSpotsForCampus(fulafia);

      expect(spots, isNotEmpty);
      expect(spots, contains('Main Library Gate'));
      expect(spots, contains('Senate Building'));
      expect(spots, contains('Main Campus Gate'));
      expect(spots, contains('Faculty of Science Complex'));
    });

    test('CampusConfig resolves safe meetup spots for UNILAG', () {
      final unilag = CampusModel.unilag;
      final spots = CampusConfig.getMeetupSpotsForCampus(unilag);

      expect(spots, isNotEmpty);
      expect(spots, contains('Senate Building'));
      expect(spots, contains('Main Gate'));
      expect(spots, contains('UNILAG Lagoon Front'));
    });

    test('CampusConfig resolves safe meetup spots for UNIBEN', () {
      final uniben = CampusModel.uniben;
      final spots = CampusConfig.getMeetupSpotsForCampus(uniben);

      expect(spots, isNotEmpty);
      expect(spots, contains('Ugbowo Main Gate'));
      expect(spots, contains('Hall 2 Car Park'));
      expect(spots, contains('Basement'));
    });

    test('CampusConfig provides default fallback spots for newly onboarded campus without explicit spots', () {
      const customCampus = CampusModel(
        id: 'absu',
        name: 'Abia State University',
        shortName: 'ABSU',
        city: 'Uturu',
        state: 'Abia',
        latitude: 5.83,
        longitude: 7.40,
        meetupSpots: [],
      );
      final spots = CampusConfig.getMeetupSpotsForCampus(customCampus);

      expect(spots, isNotEmpty);
      expect(spots.any((s) => s.contains('Gate') || s.contains('Building') || s.contains('Complex')), isTrue);
    });
  });

  group('DealOffer Model & Negotiation State', () {
    test('DealOffer fromJson correctly parses pending marketplace offer', () {
      final json = {
        'id': 'offer_123',
        'conversation_id': 'conv_456',
        'listing_id': 'item_789',
        'listing_type': 'marketplace',
        'buyer_id': 'buyer_1',
        'seller_id': 'seller_2',
        'amount': 15000.0,
        'counter_amount': null,
        'status': 'pending',
        'seller_confirmed_at': null,
        'buyer_confirmed_at': null,
        'created_at': '2026-10-21T10:00:00.000Z',
        'updated_at': '2026-10-21T10:00:00.000Z',
      };

      final offer = DealOffer.fromJson(json);

      expect(offer.id, 'offer_123');
      expect(offer.amount, 15000.0);
      expect(offer.effectiveAmount, 15000.0);
      expect(offer.isPending, isTrue);
      expect(offer.isAccepted, isFalse);
      expect(offer.isDeclined, isFalse);
    });

    test('DealOffer reflects counter offer effective amount and status', () {
      final json = {
        'id': 'offer_123',
        'conversation_id': 'conv_456',
        'listing_id': 'item_789',
        'listing_type': 'marketplace',
        'buyer_id': 'buyer_1',
        'seller_id': 'seller_2',
        'amount': 15000.0,
        'counter_amount': 17500.0,
        'status': 'countered',
        'created_at': '2026-10-21T10:00:00.000Z',
        'updated_at': '2026-10-21T10:30:00.000Z',
      };

      final offer = DealOffer.fromJson(json);

      expect(offer.amount, 15000.0);
      expect(offer.counterAmount, 17500.0);
      expect(offer.effectiveAmount, 17500.0);
      expect(offer.isCountered, isTrue);
      expect(offer.isPending, isFalse);
    });

    test('DealOffer toJson preserves confirmation timestamps', () {
      final now = DateTime.now().toUtc();
      final offer = DealOffer(
        id: 'offer_999',
        conversationId: 'conv_1',
        listingId: 'item_1',
        buyerId: 'b_1',
        sellerId: 's_1',
        amount: 20000,
        status: 'seller_confirmed',
        sellerConfirmedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      final map = offer.toJson();

      expect(map['status'], 'seller_confirmed');
      expect(map['seller_confirmed_at'], now.toIso8601String());
      expect(map.containsKey('buyer_confirmed_at'), isFalse);
    });

    test('DealOffer verifiedHandoverCode is deterministic and cross-platform stable', () {
      final now = DateTime.now().toUtc();
      final offer1 = DealOffer(
        id: 'offer_777_buyer_and_seller',
        conversationId: 'conv_1',
        listingId: 'item_1',
        buyerId: 'b_1',
        sellerId: 's_1',
        amount: 5000,
        createdAt: now,
        updatedAt: now,
      );

      final codeFirstPass = offer1.verifiedHandoverCode;
      final codeSecondPass = offer1.verifiedHandoverCode;

      // Must be deterministic on repeat calls
      expect(codeFirstPass, equals(codeSecondPass));
      expect(codeFirstPass.length, 4);
      expect(int.tryParse(codeFirstPass), isNotNull);

      // Must prioritize explicit code when supplied by database
      final explicitOffer = DealOffer(
        id: 'offer_777_buyer_and_seller',
        conversationId: 'conv_1',
        listingId: 'item_1',
        buyerId: 'b_1',
        sellerId: 's_1',
        amount: 5000,
        handoverCode: '4321',
        createdAt: now,
        updatedAt: now,
      );
      expect(explicitOffer.verifiedHandoverCode, '4321');
    });
  });

  group('Safety Flag and Message Encoding Rules', () {
    test('Identifies sensitive off-platform payment keywords and flags message', () {
      const sensitiveKeywords = ['opay', 'transfer', 'bank', 'account'];

      bool shouldFlag(String text) {
        final lower = text.toLowerCase();
        return sensitiveKeywords.any((kw) => lower.contains(kw));
      }

      expect(shouldFlag('Send the money to my OPay account'), isTrue);
      expect(shouldFlag('Can I do a bank transfer right now?'), isTrue);
      expect(shouldFlag('My account number is 0123456789'), isTrue);
      expect(shouldFlag('Is this textbook still available?'), isFalse);
    });

    test('Safety prefix prepends correctly without double prefixing', () {
      String sanitize(String text) {
        final lower = text.toLowerCase();
        if (lower.contains('opay') || lower.contains('bank')) {
          if (!text.startsWith('[SAFETY_FLAG]')) {
            return '[SAFETY_FLAG] $text';
          }
        }
        return text;
      }

      final flaggedOnce = sanitize('Send to OPay');
      expect(flaggedOnce, '[SAFETY_FLAG] Send to OPay');

      final flaggedAgain = sanitize(flaggedOnce);
      expect(flaggedAgain, '[SAFETY_FLAG] Send to OPay');
    });

    test('Meetup proposal message string format is well-formed', () {
      const spot = 'Campus Main Gate Security Post';
      const encoded = '[MEETUP:$spot]';

      expect(encoded.startsWith('[MEETUP:'), isTrue);
      expect(encoded.endsWith(']'), isTrue);
      final extracted = encoded.substring(8, encoded.length - 1);
      expect(extracted, spot);
    });

    test('Offer proposal message string format is well-formed', () {
      const amount = '18500';
      const encoded = '[OFFER:$amount]';

      expect(encoded.startsWith('[OFFER:'), isTrue);
      expect(encoded.endsWith(']'), isTrue);
      final extracted = encoded.substring(7, encoded.length - 1);
      expect(extracted, amount);
      expect(double.tryParse(extracted), 18500.0);
    });
  });

  group('Conversation and ChatMessage Models', () {
    test('Conversation serialization and deserialization', () {
      final json = {
        'id': 'conv_1',
        'listing_id': 'list_99',
        'listing_type': 'marketplace',
        'participant_1': 'u1',
        'participant_2': 'u2',
        'last_message_at': '2026-10-21T12:00:00.000Z',
        'created_at': '2026-10-21T10:00:00.000Z',
        'last_message_text': 'Deal agreed!',
        'last_message_sender_id': 'u1',
      };

      final conv = Conversation.fromJson(json);

      expect(conv.id, 'conv_1');
      expect(conv.listingType, 'marketplace');
      expect(conv.lastMessageText, 'Deal agreed!');
      expect(conv.lastMessageAt, isNotNull);
    });

    test('ChatMessage model parses read state and timestamps', () {
      final json = {
        'id': 'msg_1',
        'conversation_id': 'conv_1',
        'sender_id': 'u1',
        'content': '[MEETUP:Central Library]',
        'is_read': true,
        'created_at': '2026-10-21T12:05:00.000Z',
      };

      final msg = ChatMessage.fromJson(json);

      expect(msg.id, 'msg_1');
      expect(msg.isRead, isTrue);
      expect(msg.content, '[MEETUP:Central Library]');
    });
  });
}
