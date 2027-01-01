import 'dart:math' as math;
import '../campus.dart';
import '../data/models/models.dart' show HousingListing;
import 'package:intl/intl.dart';

final _naira = NumberFormat.currency(locale: 'en_NG', symbol: '₦', decimalDigits: 0);
String naira(num amount) => _naira.format(amount);

String rentPeriodLabel(String p) => switch (p) {
      'monthly' => '/ mo',
      'session' => '/ session',
      'semester' => '/ semester',
      _ => '/ yr',
    };

/// What the price of a place covers: "/ yr", or "for 5 months" when someone passes on their room.
String periodOf(HousingListing l) => l.takeoverUntil == null ? rentPeriodLabel(l.rentPeriod) : 'for ${stayLength(l.takeoverFrom, l.takeoverUntil!)}';

/// "5 months", "6 weeks", "1 year". Counts from today once the first day has passed.
String stayLength(DateTime? from, DateTime until, {DateTime? today}) {
  final t = today ?? DateTime.now(), start = from == null || from.isBefore(t) ? DateTime(t.year, t.month, t.day) : from;
  final days = math.max(0, until.difference(start).inHours / 24).round(), months = (days / 30.44).round();
  String say(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
  return days < 14 ? say(days, 'day') : days < 55 ? say((days / 7).round(), 'week') : months == 12 ? '1 year' : say(months, 'month');
}

String dayName(DateTime d) => DateFormat('EEE d MMM').format(d);
String fullDay(DateTime d) => DateFormat('d MMM yyyy').format(d);

/// "today", "tomorrow", "in 5 days".
String daysUntil(DateTime d, {DateTime? today}) {
  final t = today ?? DateTime.now(), n = DateTime(d.year, d.month, d.day).difference(DateTime(t.year, t.month, t.day)).inHours / 24;
  return switch (n.round()) { <= 0 => 'today', 1 => 'tomorrow', final n => 'in $n days' };
}

/// What the database calls a date: 2027-06-14.
String isoDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return DateFormat('d MMM').format(t);
}

String titleCase(String s) => s
    .split(RegExp(r'[_\s]+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// Straight-line distance to [campus], for "1.2 km from campus" labels.
String distanceFromCampus(double lat, double lng, Campus campus) {
  double rad(double d) => d * math.pi / 180;
  final a = math.pow(math.sin(rad(lat - campus.lat) / 2), 2) +
      math.cos(rad(lat)) * math.cos(rad(campus.lat)) * math.pow(math.sin(rad(lng - campus.lng) / 2), 2);
  final m = 2 * 6371008.8 * math.asin(math.sqrt(a));
  return m < 1000 ? '${(m / 50).round() * 50} m from campus' : '${(m / 1000).toStringAsFixed(1)} km from campus';
}
