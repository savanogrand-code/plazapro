import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/utils/format.dart';
import 'package:plaza/features/friday/friday_data.dart';
import 'package:plaza/features/friday/friday_screen.dart' show dealFor;
import 'package:plaza/features/moving/moving_data.dart';
import 'package:plaza/features/takeover/takeover_form.dart' show landlordNumber;

void main() {
  test('a thing goes where it belongs', () {
    expect({for (final s in ['Standing fan', 'Small Fridge', 'Gas cooker', 'HP laptop', 'Bunk bed', 'Reading table', 'Textbooks', 'White sneakers', 'Pot', 'Fancy thing', '']) s: guessCategory(s)}, {
      'Standing fan': 'appliances', 'Small Fridge': 'appliances', 'Gas cooker': 'appliances', 'HP laptop': 'electronics', 'Bunk bed': 'furniture', 'Reading table': 'furniture', //
      'Textbooks': 'books', 'White sneakers': 'fashion', 'Pot': 'other', 'Fancy thing': 'other', '': 'other',
    });
  });

  test('the next weekends, over the end of a year', () {
    expect([for (final d in weekendDays(DateTime(2026, 12, 30, 22))) isoDay(d)], ['2027-01-02', '2027-01-03', '2027-01-09', '2027-01-10']);
    expect(isoDay(weekendDays(DateTime(2027, 1, 2)).first), '2027-01-03');
  });

  test('a sale survives missing parts', () {
    final s = MovingSale.fromJson(const {'id': 'a', 'total': 30000, 'left': 1});
    expect((s.price, s.things, s.live, s.photos.length, s.items.length), ('₦30,000', '1 thing', true, 0, 0));
    expect(MovingSale.fromJson(const {'id': 'a', 'total': 30000, 'all_price': 25000}).price, '₦25,000');
  });

  test('how long is left', () {
    final today = DateTime(2027, 1, 1);
    expect(stayLength(null, DateTime(2027, 6, 1), today: today), '5 months');
    expect(stayLength(DateTime(2027, 2, 1), DateTime(2027, 6, 1), today: today), '4 months');
    expect((daysUntil(today, today: today), daysUntil(DateTime(2027, 1, 2), today: today), daysUntil(DateTime(2027, 1, 6), today: today)), ('today', 'tomorrow', 'in 5 days'));
  });

  test('a landlord’s number, however it is typed', () {
    expect([for (final s in ['0803 123 4567', '+234 803 123 4567', '2348031234567', '12345', '0123456789']) landlordNumber(s)], ['08031234567', '08031234567', '08031234567', null, null]);
  });

  test('Friday prices are round and never less off than promised', () {
    for (final price in [300, 1000, 1850, 4999, 20000, 90000, 333333]) {
      for (var off = 10; off <= 70; off += 5) {
        final p = dealFor(price, off);
        expect(p <= price * (100 - off) / 100 && p > 0, true, reason: '$price $off');
      }
    }
    expect((dealFor(20000, 20), dealFor(4999, 10), percentOff(7000, 9000)), (16000, 4400, 22));
  });

  test('the clock', () {
    expect([for (final (n, u) in clockParts(const Duration(days: 1, hours: 2, minutes: 3))) '$n $u'], ['1 day', '2 hrs', '3 min']);
    expect([for (final (n, u) in clockParts(const Duration(hours: 2, minutes: 3, seconds: 4))) '$n $u'], ['2 hrs', '3 min', '4 sec']);
  });
}
