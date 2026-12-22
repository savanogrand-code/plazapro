import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/campus_model.dart';

const _key = 'plaza_admin_campus';
String? _saved;

/// Call before the first screen, so nothing loads for the wrong campus.
Future<void> restoreAdminCampus() async {
  try {
    _saved = (await SharedPreferences.getInstance()).getString(_key);
  } catch (_) {}
}

/// The campus the console is looking at. Null means every campus.
/// Separate from the first app's own campus, which always has one.
class AdminCampusNotifier extends StateNotifier<String?> {
  AdminCampusNotifier() : super(_saved);

  Future<void> choose(String? campusId) async {
    state = _saved = campusId;
    try {
      final prefs = await SharedPreferences.getInstance();
      campusId == null ? await prefs.remove(_key) : await prefs.setString(_key, campusId);
    } catch (_) {}
  }
}

final adminCampusProvider = StateNotifierProvider<AdminCampusNotifier, String?>((ref) => AdminCampusNotifier());

/// Every campus in the database, open ones first.
final adminCampusesProvider = FutureProvider<List<CampusModel>>((ref) async {
  final rows = await Supabase.instance.client
      .from('campuses')
      .select()
      .order('is_active', ascending: false)
      .order('name', ascending: true);
  return rows.map(CampusModel.fromJson).toList();
});

/// "UNILAG", or "All campuses" for null.
String adminCampusLabel(WidgetRef ref, String? id) {
  if (id == null) return 'All campuses';
  final campuses = ref.watch(adminCampusesProvider).value ?? const <CampusModel>[];
  for (final c in campuses) {
    if (c.id == id) return c.shortName;
  }
  return id.toUpperCase();
}

extension CampusScope<T> on PostgrestFilterBuilder<T> {
  /// Keeps only rows of [campusId]; leaves the query alone for null.
  PostgrestFilterBuilder<T> inCampus(String? campusId) => campusId == null ? this : eq('campus_id', campusId);
}

class CampusRequest {
  CampusRequest.fromJson(Map<String, dynamic> j)
      : name = (j['campus_name'] as String? ?? '').trim(),
        state = j['state'] as String?;
  final String name;
  final String? state;
}

/// Requests from "My campus isn't listed", most asked-for first.
/// Spelling is only matched loosely: capitals and spaces don't matter.
List<(String, int)> countRequests(List<CampusRequest> requests) {
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final r in requests) {
    final key = r.name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (key.isEmpty) continue;
    names.putIfAbsent(key, () => r.name);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final keys = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  return [for (final k in keys) (names[k]!, counts[k]!)];
}

final campusRequestsProvider = FutureProvider.autoDispose<List<CampusRequest>>((ref) async {
  final rows = await Supabase.instance.client.from('campus_requests').select('campus_name, state').limit(1000);
  return rows.map(CampusRequest.fromJson).toList();
});

typedef CampusCounts = ({int people, int lodges, int items});

final campusCountsProvider = FutureProvider.autoDispose.family<CampusCounts, String>((ref, id) async {
  final db = Supabase.instance.client;
  Future<int> count(String table) => db.from(table).count(CountOption.exact).eq('campus_id', id);
  final n = await Future.wait([count('profiles'), count('listings'), count('marketplace_listings')]);
  return (people: n[0], lodges: n[1], items: n[2]);
});

/// Opens or closes a campus. Throws when the account isn't allowed to: the
/// database then changes nothing instead of returning an error.
Future<void> setCampusOpen(String id, bool open) async {
  final rows = await Supabase.instance.client.from('campuses').update({'is_active': open}).eq('id', id).select('id');
  if (rows.isEmpty) throw StateError('Only admins can open or close a campus.');
}

/// Adds a campus, closed until someone opens it.
Future<void> addCampus({
  required String name,
  required String shortName,
  required String city,
  required String state,
  required double latitude,
  required double longitude,
}) =>
    Supabase.instance.client.from('campuses').insert({
      'id': campusIdFrom(shortName),
      'name': name,
      'short_name': shortName,
      'code': shortName,
      'city': city,
      'state': state,
      'latitude': latitude,
      'longitude': longitude,
      'is_active': false,
    });

String campusIdFrom(String shortName) =>
    shortName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
