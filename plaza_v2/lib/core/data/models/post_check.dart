/// One of my posts that Plaza asked about: is it still available?
class PostCheck {
  const PostCheck({required this.section, required this.id, required this.title, this.photo, this.price, this.hidesAt, this.hidden = false});
  factory PostCheck.fromJson(Map<String, dynamic> j) => PostCheck(
        section: j['section'] as String,
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Your post',
        photo: j['photo'] as String?,
        price: j['price'] as num?,
        hidesAt: DateTime.tryParse('${j['hides_at']}')?.toLocal(),
        hidden: j['hidden_at'] != null,
      );

  /// market, housing or roommates
  final String section, id, title;
  final String? photo;
  final num? price;

  /// When it will be hidden without an answer. Null while hiding is switched off.
  final DateTime? hidesAt;
  final bool hidden;

  String get route => '/$section/$id';
  String get gone => switch (section) { 'housing' => 'Taken', 'roommates' => 'Found someone', _ => 'Sold' };

  /// "Hides tomorrow", "Hides in 5 days", or null.
  String? note(DateTime now) {
    if (hidden) return 'Hidden from everyone';
    if (hidesAt == null) return null;
    final days = hidesAt!.difference(now).inHours / 24;
    return days < 1 ? 'Hides soon' : days < 2 ? 'Hides tomorrow' : 'Hides in ${days.floor()} days';
  }
}
