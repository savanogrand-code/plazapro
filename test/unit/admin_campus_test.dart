import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/features/admin/providers/admin_analytics_provider.dart';
import 'package:plaza/features/admin/providers/admin_campus_provider.dart';

void main() {
  test('campus requests are counted despite capitals and spaces, most first', () {
    final r = [for (final n in ['UNIJOS', 'Uni Lag', 'unijos ', 'uni  lag', 'UniJos', '  ']) CampusRequest.fromJson({'campus_name': n})];
    expect(countRequests(r), [('UNIJOS', 3), ('Uni Lag', 2)]);
  });

  test('campus id comes from the short name', () {
    expect(campusIdFrom('UNIJOS'), 'unijos');
    expect(campusIdFrom(' Fed. Poly (Nasarawa) '), 'fed-poly-nasarawa');
    expect(campusIdFrom('...'), '');
  });

  test('weeks start on Monday and end with this week, across a new year', () {
    final w = lastWeeks(DateTime(2027, 1, 3, 23), n: 2); // a Sunday
    expect(w, [DateTime(2026, 12, 21), DateTime(2026, 12, 28)]);
    expect(lastWeeks(DateTime(2027, 1, 4)).last, DateTime(2027, 1, 4));
  });
}
