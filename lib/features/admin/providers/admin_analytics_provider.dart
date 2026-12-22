import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_campus_provider.dart';

/// Real counts only, for the chosen campus.
class PlatformAnalyticsData {
  const PlatformAnalyticsData({
    required this.people,
    required this.verified,
    required this.lodges,
    required this.items,
    required this.services,
    required this.events,
    required this.materials,
    required this.weeklySignups,
  });

  final int people, verified, lodges, items, services, events, materials;

  /// Last eight weeks, oldest first: the day each week starts (Monday) and its sign-ups.
  final List<(DateTime, int)> weeklySignups;

  int get listings => lodges + items + services + events + materials;
}

/// Mondays of the last [n] weeks, oldest first, ending with this week.
List<DateTime> lastWeeks(DateTime now, {int n = 8}) {
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  return [for (var i = n - 1; i >= 0; i--) DateTime(monday.year, monday.month, monday.day - 7 * i)];
}

final adminAnalyticsProvider = FutureProvider.autoDispose<PlatformAnalyticsData>((ref) async {
  final campus = ref.watch(adminCampusProvider);
  final db = Supabase.instance.client;
  PostgrestFilterBuilder<int> count(String table) => db.from(table).count(CountOption.exact).inCampus(campus);

  final weeks = lastWeeks(DateTime.now());
  String utc(DateTime d) => d.toUtc().toIso8601String();
  final n = await Future.wait([
    count('profiles'),
    count('profiles').eq('is_verified', true),
    count('listings').eq('status', 'active'),
    count('marketplace_listings').eq('status', 'active'),
    count('campus_services').eq('status', 'active'),
    count('campus_events').eq('status', 'active'),
    count('academic_materials'),
    for (final w in weeks)
      count('profiles').gte('created_at', utc(w)).lt('created_at', utc(DateTime(w.year, w.month, w.day + 7))),
  ]);
  return PlatformAnalyticsData(
    people: n[0],
    verified: n[1],
    lodges: n[2],
    items: n[3],
    services: n[4],
    events: n[5],
    materials: n[6],
    weeklySignups: [for (var i = 0; i < weeks.length; i++) (weeks[i], n[7 + i])],
  );
});
