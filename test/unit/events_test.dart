import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/events/models/event_model.dart';

void main() {
  group('Events QR Ticketing & Check-In Tests', () {
    test('CampusEvent JSON roundtrip with multi-campus campus_id and copyWith', () {
      final now = DateTime.now();
      final event = CampusEvent(
        id: 'evt_tech_fest_01',
        organizerId: 'usr_org_100',
        campusId: 'fulafia',
        organizerName: 'NACOS FULAFIA',
        title: 'Annual Campus Hackathon & Tech Summit',
        description: 'Join top developers, designers, and students across Lafia.',
        category: EventCategory.tech,
        venue: 'Faculty of Science Main Auditorium',
        eventDate: now.add(const Duration(days: 7)),
        timeString: '10:00 AM - 4:00 PM',
        bannerUrl: 'https://images.unsplash.com/photo-1511578314322-379afb476865',
        isFree: false,
        regularPrice: 1500,
        vipPrice: 5000,
        capacity: 350,
        attendeesCount: 120,
        status: 'active',
        createdAt: now,
      );

      final json = event.toJson();
      expect(json['id'], 'evt_tech_fest_01');
      expect(json['campus_id'], 'fulafia');
      expect(json['title'], 'Annual Campus Hackathon & Tech Summit');
      expect(json['category'], 'tech');
      expect(json['regular_price'], 1500);
      expect(json['vip_price'], 5000);
      expect(json['capacity'], 350);

      final deserialized = CampusEvent.fromJson(json);
      expect(deserialized.id, event.id);
      expect(deserialized.campusId, 'fulafia');
      expect(deserialized.title, event.title);
      expect(deserialized.regularPrice, 1500);
      expect(deserialized.vipPrice, 5000);

      // Test copyWith
      final updated = event.copyWith(
        attendeesCount: 121,
        status: 'ended',
      );
      expect(updated.attendeesCount, 121);
      expect(updated.status, 'ended');
      expect(updated.id, event.id);
      expect(updated.campusId, 'fulafia');
    });

    test('EventCategory correctly parses categories and labels', () {
      expect(EventCategoryX.fromString('dinner'), EventCategory.dinner);
      expect(EventCategoryX.fromString('party'), EventCategory.party);
      expect(EventCategoryX.fromString('academic'), EventCategory.academic);
      expect(EventCategoryX.fromString('tech'), EventCategory.tech);
      expect(EventCategoryX.fromString('sports'), EventCategory.sports);
      expect(EventCategoryX.fromString('faith'), EventCategory.faith);
      expect(EventCategoryX.fromString('unknown_type'), EventCategory.other);

      expect(EventCategory.dinner.displayName, contains('Dinners'));
      expect(EventCategory.tech.displayName, contains('Tech'));
      expect(EventCategory.academic.displayName, contains('Tutorials'));
    });

    test('EventTicket JSON roundtrip and status lifecycle transition', () {
      final now = DateTime.now();
      final ticket = EventTicket(
        id: 'tkt_001',
        eventId: 'evt_tech_fest_01',
        eventTitle: 'Annual Campus Hackathon & Tech Summit',
        venue: 'Science Auditorium',
        eventDate: now.add(const Duration(days: 7)),
        timeString: '10:00 AM',
        bannerUrl: 'https://images.unsplash.com/photo-1511578314322-379afb476865',
        userId: 'usr_student_99',
        userName: 'David Okon',
        ticketType: 'vip',
        pricePaid: 5000,
        ticketCode: 'PLZ-EVT-7722',
        status: 'valid',
        purchasedAt: now,
      );

      final json = ticket.toJson();
      expect(json['id'], 'tkt_001');
      expect(json['event_id'], 'evt_tech_fest_01');
      expect(json['ticket_code'], 'PLZ-EVT-7722');
      expect(json['ticket_type'], 'vip');
      expect(json['price_paid'], 5000);
      expect(json['status'], 'valid');

      final deserialized = EventTicket.fromJson(json);
      expect(deserialized.ticketCode, 'PLZ-EVT-7722');
      expect(deserialized.status, 'valid');

      // Test check-in status update via copyWith
      final checkedIn = ticket.copyWith(status: 'used');
      expect(checkedIn.status, 'used');
      expect(checkedIn.ticketCode, ticket.ticketCode);
      expect(checkedIn.pricePaid, ticket.pricePaid);
    });

    test('Multi-campus event scoping isolates campus feeds', () {
      final now = DateTime.now();
      final events = [
        CampusEvent(
          id: 'e1',
          organizerId: 'o1',
          campusId: 'fulafia',
          organizerName: 'SUG',
          title: 'FULAFIA Freshers Orientation Night',
          description: '',
          category: EventCategory.party,
          venue: 'Multipurpose Hall',
          eventDate: now,
          bannerUrl: '',
          isFree: true,
          createdAt: now,
        ),
        CampusEvent(
          id: 'e2',
          organizerId: 'o2',
          campusId: 'unilag',
          organizerName: 'Engineering Faculty',
          title: 'UNILAG Tech Expo & Career Fair',
          description: '',
          category: EventCategory.tech,
          venue: 'Jelili Adebisi Hall',
          eventDate: now,
          bannerUrl: '',
          isFree: false,
          createdAt: now,
        ),
        CampusEvent(
          id: 'e3',
          organizerId: 'o3',
          campusId: 'fulafia',
          organizerName: 'Gospel Fellowship',
          title: 'Campus Worship Festival',
          description: '',
          category: EventCategory.faith,
          venue: 'Main Bowl',
          eventDate: now,
          bannerUrl: '',
          isFree: true,
          createdAt: now,
        ),
      ];

      final fulafiaEvents = events.where((e) => e.campusId == 'fulafia').toList();
      expect(fulafiaEvents.length, 2);
      expect(fulafiaEvents.map((e) => e.id), containsAll(['e1', 'e3']));

      final unilagEvents = events.where((e) => e.campusId == 'unilag').toList();
      expect(unilagEvents.length, 1);
      expect(unilagEvents.first.id, 'e2');
    });
  });
}
