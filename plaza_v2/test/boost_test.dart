import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/data/models/models.dart';
import 'package:plaza/features/events/event_money.dart';
import 'package:plaza/features/payments/boost.dart';

void main() {
  final now = DateTime(2027, 1, 1, 12);
  const all = [(days: 3, price: 500), (days: 7, price: 1000), (days: 14, price: 1800)];
  List<int> days(DateTime? event, [DateTime? until]) => [for (final t in usefulTiers(all, event, until, now)) t.days];

  test('an event is not offered a boost longer than it needs', () {
    expect(days(null), [3, 7, 14]);
    expect(days(now.add(const Duration(days: 2))), [3]);
    expect(days(now.add(const Duration(days: 5))), [3, 7]);
    expect(days(now.add(const Duration(days: 60))), [3, 7, 14]);
    expect(days(now.add(const Duration(days: 5)), now.add(const Duration(days: 6))), isEmpty);
    expect(days(now.add(const Duration(days: 5)), now.subtract(const Duration(days: 6))), [3, 7]);
  });
  test('a boost that ended is not shown as one', () {
    expect(isBoosted({'featured_until': DateTime.now().add(const Duration(hours: 1)).toUtc().toIso8601String()}), true);
    expect(isBoosted({'featured_until': '2026-01-01T00:00:00Z', 'is_featured': true}), false);
    expect(isBoosted({'is_featured': true}), false);
  });
  test('the organizer sees the same share the database works out', () {
    expect(organizerShare(1550, 5), 1550 - 78);
    expect(organizerShare(1000, 0), 1000);
    expect(percentText(5.0), '5%');
    expect(percentText(7.5), '7.5%');
  });
}
