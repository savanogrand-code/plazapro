import 'package:flutter_test/flutter_test.dart';
import 'package:plaza/core/data/models/review.dart';

Review r(int rating, [String? comment]) => Review.fromJson({'id': '1', 'reviewer_id': 'p', 'rating': rating, 'comment': comment, 'created_at': '2026-08-19T10:00:00Z'});

void main() {
  test('average and count', () {
    expect(averageRating([]), null);
    expect(averageRating([r(3), r(4), r(4)]), '3.7');
    expect([reviewCount(1), reviewCount(3)], ['1 review', '3 reviews']);
  });
  test('labels are taken out of the comment', () {
    final a = r(4, 'Very honest\n\nTags: Friendly, On time');
    expect([a.comment, a.tags], ['Very honest', ['Friendly', 'On time']]);
    final b = r(4, 'Tags: Friendly');
    expect([b.comment, b.tags], ['', ['Friendly']]);
    expect([r(4).comment, r(4, 'Ask about Tags: none').comment], ['', 'Ask about Tags: none']);
  });
}
