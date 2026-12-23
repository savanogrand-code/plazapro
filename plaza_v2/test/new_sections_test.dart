import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/utils/contact.dart';
import 'package:plaza/features/events/door_screens.dart';
import 'package:plaza/features/food/food_data.dart';
import 'package:plaza/features/services/service_screens.dart';
import 'package:plaza/features/study/exam_text.dart';
import 'package:plaza/features/study/study_data.dart';
import 'package:plaza/features/study/study_screens.dart';

void main() {
  test('phone numbers become WhatsApp numbers', () {
    for (final n in ['0803 123 4567', '+234 803 123 4567', '2348031234567', '8031234567', '002348031234567', '+234 0803 123 4567']) {
      expect(intlNumber(n), '2348031234567', reason: n);
    }
    expect(intlNumber('+44 7700 900123'), '447700900123');
    for (final n in [null, '', '0803', '08000000000', '2348000000000', 'call me', '12345678901234567']) {
      expect(intlNumber(n), isNull, reason: '$n');
    }
  });

  final k = Kitchen.fromJson({'id': 'k1', 'name': 'Mama Put', 'whatsapp_number': '08031234567', 'delivery_fee': 200, 'status': 'active'});
  final other = Kitchen.fromJson({'id': 'k2', 'name': 'Other', 'status': 'active'});
  final rice = Dish.fromJson({'id': 'd1', 'kitchen_id': 'k1', 'name': 'Rice', 'price': 1500, 'extra_options': [{'name': 'Egg', 'price': 300}, {'price': 5}]});
  final soup = Dish.fromJson({'id': 'd2', 'kitchen_id': 'k2', 'name': 'Soup', 'price': 1000, 'category': 'pastries'});

  test('an order adds up and stays with one kitchen', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final order = c.read(orderProvider.notifier);
    order.add(k, rice, const []);
    order.add(k, rice, const []);
    order.add(k, rice, rice.extras);
    var lines = c.read(orderProvider).lines;
    expect(lines.map((l) => l.count), [2, 1]);
    expect(orderTotal(lines), 4800);
    final text = orderMessage(kitchen: k, lines: lines, name: 'Ada', address: 'Room 4', delivery: true, note: 'less pepper');
    expect(text, allOf(contains('2 x Rice = ₦3,000'), contains('1 x Rice + Egg = ₦1,800'), contains('Delivery: ₦200'), contains('Total: ₦5,000'), contains('Room 4'), contains('less pepper')));
    expect(orderMessage(kitchen: k, lines: lines, name: 'Ada', address: '', delivery: false), allOf(contains('Total: ₦4,800'), contains('pick it up'), isNot(contains('Delivery'))));
    order.add(other, soup, const []);
    lines = c.read(orderProvider).lines;
    expect(lines.single.dish.id, 'd2');
    order.setCount(lines.single, 0);
    expect(c.read(orderProvider).kitchen, isNull);
    expect(soup.category, 'bakes');
  });

  test("the first app's stock picture isn't shown as someone's work", () {
    final s = Service.fromJson({'id': '1', 'provider_id': 'u', 'portfolio_photos': ['https://images.unsplash.com/x', 'https://res.cloudinary.com/a.jpg'], 'packages': [{'title': 'Low cut', 'price': 1500}, {'title': ''}], 'phone': '08000000000'});
    expect(s.photos, ['https://res.cloudinary.com/a.jpg']);
    expect(s.packages.single.price, 1500);
    expect(intlNumber(s.phone), isNull);
  });

  test('the door only says yes when the ticket was admitted', () {
    expect(readAnswer({'status': 'admitted', 'attendee_name': 'Ada', 'ticket_type': 'vip'}).title, 'Let them in');
    expect(readAnswer({'status': 'already_used', 'message': 'Used at 7:30'}).title, 'Already used');
    for (final s in ['invalid', 'wrong_event', 'not_allowed', 'something new', null]) {
      expect(readAnswer({'status': s}).title, "Don't let them in", reason: '$s');
    }
  });

  test('a paper is cut into its questions', () {
    final q = splitQuestions('Answer all\nquestions.\n1. First (a) x\n(b) y\n\n2(a). Second\n2(b). Third, 3.5 mL\nSECTION B\n10) Tenth');
    expect(q, ['Answer all\nquestions.', '1. First (a) x\n(b) y', '2(a). Second', '2(b). Third, 3.5 mL', 'SECTION B', '10) Tenth']);
    expect(splitQuestions('  '), isEmpty);
  });

  test('only files in our own storage are opened', () {
    expect(isOurFile('https://api.plazapro.shop/storage/v1/object/public/academic-docs/verified/a.pdf'), isTrue);
    for (final u in ['', 'http://api.plazapro.shop/storage/v1/object/public/academic-docs/a.pdf', 'https://evil.example/storage/v1/object/public/academic-docs/a.pdf', 'https://api.plazapro.shop.evil.example/storage/v1/object/public/academic-docs/a.pdf', 'https://api.plazapro.shop/auth/v1/a.pdf']) {
      expect(isOurFile(u), isFalse, reason: u);
    }
  });

  test('the helper answer reads as plain words', () {
    expect(readableAnswer('## Model answer\n* **Key**: x\n---\n`a` ** b').map((s) => s.text).join(), 'Model answer\n•  Key: x\n\na  b\n');
  });
}
