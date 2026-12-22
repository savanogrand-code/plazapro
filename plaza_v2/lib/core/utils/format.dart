import 'dart:math' as math;
import '../campus.dart';
import 'package:intl/intl.dart';

final _naira = NumberFormat.currency(locale: 'en_NG', symbol: '₦', decimalDigits: 0);
String naira(num amount) => _naira.format(amount);

String rentPeriodLabel(String p) => switch (p) {
      'monthly' => '/ mo',
      'session' => '/ session',
      'semester' => '/ semester',
      _ => '/ yr',
    };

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
