import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'providers.dart';
import 'seen.dart';

class Campus {
  const Campus({required this.id, required this.name, required this.shortName, this.city, this.state, required this.lat, required this.lng});
  final String id, name, shortName;
  final String? city, state;
  final double lat, lng;

  /// "Lafia, Nasarawa State"
  String get place => [city, state].whereType<String>().join(', ');

  static const columns = 'id,name,short_name,city,state,latitude,longitude';

  factory Campus.fromJson(Map<String, dynamic> j) => Campus(
        id: j['id'] as String,
        name: j['name'] as String,
        shortName: j['short_name'] as String? ?? j['name'] as String,
        city: j['city'] as String?,
        state: j['state'] as String?,
        lat: (j['latitude'] as num?)?.toDouble() ?? firstCampus.lat,
        lng: (j['longitude'] as num?)?.toDouble() ?? firstCampus.lng,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'short_name': shortName, 'city': city, 'state': state, 'latitude': lat, 'longitude': lng};
}

/// Plaza's first campus: what people see until they choose another.
const firstCampus = Campus(
  id: 'fulafia',
  name: 'Federal University of Lafia',
  shortName: 'FULAFIA',
  city: 'Lafia',
  state: 'Nasarawa State',
  lat: 8.506,
  lng: 8.5227,
);

/// Campuses open on Plaza.
final campusesProvider = AsyncNotifierProvider<SeenNotifier<List<Campus>>, List<Campus>>(() => SeenNotifier((ref, first) {
      final db = ref.watch(supabaseProvider);
      return first(
        'campuses',
        () => db.from('campuses').select(Campus.columns).eq('is_active', true).order('name', ascending: true),
        (rows) => [for (final r in rows as List) Campus.fromJson(r as Map<String, dynamic>)],
      );
    }));

const _key = 'campus';
Campus? _saved;

/// Call at start-up, so the first screen already shows the right campus.
Future<void> restoreCampus() async {
  try {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw != null) _saved = Campus.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {} // unreadable: start from the first campus
}

/// The campus being looked at. Lists, search and the map follow it.
class CampusNotifier extends Notifier<Campus> {
  @override
  Campus build() => _saved ?? firstCampus;

  /// Chosen by the person, and remembered on this device.
  Future<void> choose(Campus c) async {
    _saved = c;
    state = c;
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(c.toJson()));
  }

  /// Someone signed in: show their campus, unless this device has its own choice.
  Future<void> followProfile(String? campusId) async {
    if (_saved != null || campusId == null || campusId == state.id) return;
    try {
      final match = (await ref.read(campusesProvider.future)).where((c) => c.id == campusId).firstOrNull;
      if (match != null && _saved == null) state = match;
    } catch (_) {} // offline: stay where we are
  }
}

final campusProvider = NotifierProvider<CampusNotifier, Campus>(CampusNotifier.new);

/// The campus with this id if it is known, otherwise the one being looked at.
Campus campusOf(WidgetRef ref, String? id) =>
    ref.watch(campusesProvider).value?.where((c) => c.id == id).firstOrNull ?? ref.watch(campusProvider);
