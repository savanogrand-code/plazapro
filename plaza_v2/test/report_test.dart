import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/widgets/report.dart';

void main() {
  test('every reason is one the server accepts, and each list ends with something else', () {
    const known = {'scam', 'fake', 'money', 'gone', 'rude', 'banned', 'wrong', 'other'}; // send_report in supabase/reports.sql
    for (final k in ['housing', 'market', 'roommates', 'events', 'services', 'food', 'study', 'user']) {
      final r = reportReasons(k);
      expect(known.containsAll(r.keys), isTrue, reason: k);
      expect(r.keys.last, 'other');
      expect(r.values.toSet().length, r.length);
    }
  });
}
