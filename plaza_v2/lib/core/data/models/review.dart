class Review {
  Review({required this.id, required this.reviewerId, required this.rating, this.comment = '', this.tags = const [], required this.createdAt});
  final String id, reviewerId, comment;
  final int rating;
  final List<String> tags;
  final DateTime createdAt;

  /// The Android app adds the chosen labels to the end of the comment: "Great seller\n\nTags: Friendly, On time".
  factory Review.fromJson(Map<String, dynamic> j) {
    final text = (j['comment'] as String? ?? '').trim();
    final m = RegExp(r'(?:^|\n)Tags: ([^\n]+)$').firstMatch(text);
    return Review(
      id: j['id'] as String,
      reviewerId: j['reviewer_id'] as String,
      rating: (j['rating'] as num).toInt().clamp(1, 5),
      comment: (m == null ? text : text.substring(0, m.start)).trim(),
      tags: m == null ? const [] : m[1]!.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).take(6).toList(),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
    );
  }
}

/// "4.3", or null without reviews.
String? averageRating(List<Review> all) =>
    all.isEmpty ? null : (all.fold(0, (sum, r) => sum + r.rating) / all.length).toStringAsFixed(1);

String reviewCount(int n) => n == 1 ? '1 review' : '$n reviews';
