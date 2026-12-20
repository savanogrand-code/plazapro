import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/utils/format.dart';

void main() {
  test('naira formatting', () {
    expect(naira(150000), '₦150,000');
  });
  test('rent period labels', () {
    expect(rentPeriodLabel('yearly'), '/ yr');
    expect(rentPeriodLabel('session'), '/ session');
  });
  test('titleCase', () => expect(titleCase('self_contained'), 'Self Contained'));
}
