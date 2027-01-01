import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models/models.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/utils/format.dart';

/// Someone's whole room for sale (moving_out.sql). The things in it are ordinary market items.
class MovingSale {
  MovingSale.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        day = DateTime.tryParse('${j['pickup_day']}') ?? DateTime.now(),
        area = j['area'] as String? ?? '',
        note = j['note'] as String? ?? '',
        state = j['state'] as String? ?? 'live',
        left = (j['left'] as num?)?.toInt() ?? 0,
        sold = (j['sold'] as num?)?.toInt() ?? 0,
        total = (j['total'] as num?)?.toInt() ?? 0,
        allPrice = (j['all_price'] as num?)?.toInt(),
        photos = [for (final p in j['photos'] as List? ?? const []) '$p'],
        names = [for (final n in j['names'] as List? ?? const []) '$n'],
        userId = j['user_id'] as String? ?? '',
        name = j['name'] as String? ?? 'Plaza member',
        photo = j['photo'] as String?,
        verified = j['verified'] == true,
        asks = (j['asks'] as num?)?.toInt() ?? 0,
        asked = j['asked'] == true,
        items = [for (final i in j['items'] as List? ?? const []) MarketItem.fromJson(Map<String, dynamic>.from(i as Map))];

  final String id, area, note, state, userId, name;
  final DateTime day;
  final int left, sold, total, asks;
  final int? allPrice;
  final List<String> photos, names;
  final String? photo;
  final bool verified, asked;

  /// Only on the sale's own page.
  final List<MarketItem> items;

  bool get live => state == 'live';
  String get first => name.split(' ').first;
  String get things => left == 1 ? '1 thing' : '$left things';
  String get price => naira(allPrice ?? total);
  String get pickup => 'Pickup ${dayName(day)}';
}

final movingFeedProvider = AsyncNotifierProvider<FeedNotifier<MovingSale>, Feed<MovingSale>>(() => FeedNotifier((ref) {
      final repo = ref.watch(repoProvider);
      ref.watch(currentUserIdProvider);
      return (
        name: 'moving.${repo.campusId}',
        rows: (from) async {
          final r = await ref.read(supabaseProvider).rpc('moving_out', params: {'p_campus': repo.campusId, 'p_from': from, 'p_limit': feedPage}, get: true);
          return [for (final x in r as List) if (x is Map) Map<String, dynamic>.from(x)];
        },
      );
    }, read: MovingSale.fromJson, id: (s) => s.id, owner: (s) => s.userId));

/// Whether this server has moving out sales and rooms to take over. Until it's known, nothing about them shows.
final movingReadyProvider = Provider<bool>((ref) => ref.watch(movingFeedProvider).hasValue);

final movingByIdProvider = FutureProvider.autoDispose.family<MovingSale?, String>((ref, id) async {
  ref.watch(currentUserIdProvider);
  final r = await ref.watch(supabaseProvider).rpc('moving_one', params: {'p_id': id}, get: true);
  return r is Map ? MovingSale.fromJson(Map<String, dynamic>.from(r)) : null;
});

/// The sale I have up now, or null.
final myMovingProvider = FutureProvider.autoDispose<MovingSale?>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  final r = await ref.watch(supabaseProvider).rpc('my_moving', params: const {}, get: true);
  return r is Map ? MovingSale.fromJson(Map<String, dynamic>.from(r)) : null;
});

/// Whether this campus is in the weeks when many people leave (leaving_season.sql), so Home shows the "Leaving campus?" card.
final leavingSeasonProvider = FutureProvider<bool>((ref) async {
  try {
    final r = await ref.watch(supabaseProvider).from('campuses').select('leaving_season').eq('id', ref.watch(repoProvider).campusId).maybeSingle();
    return r?['leaving_season'] == true;
  } catch (_) {
    return false; // a server that doesn't have it yet, or no internet: Home is fine without the card
  }
});

/// Where a thing belongs in the market, from its name, so nobody has to choose for every item.
String guessCategory(String name) {
  const kinds = {
    'appliances': r'fans?|fridges?|freezers?|iron|kettle|blender|cookers?|stove|burner|microwave|washing|air ?con\w*|ac|generator|gen|heater|hot ?plate|toaster|fryer',
    'electronics': r'i?phones?|laptop|tv|television|speakers?|charger|power ?bank|extension|inverter|solar|console|ps[2-5]|earpods?|airpods?|headsets?|bulbs?|lamp|printer|monitor|keyboard|router|decoder',
    'furniture': r'beds?|mattress|bunk|chairs?|tables?|desk|wardrobe|shel(?:f|ves)|rack|mirror|curtains?|rugs?|carpet|sofa|couch|cupboard|stools?|pillows?|locker',
    'books': r'(?:text)?books?|novels?|handouts?|notes?',
    'fashion': r'shoes?|cloth(?:es)?|dress(?:es)?|bags?|shirts?|jeans|sneakers?|gowns?|trousers?|sandals|heels|suit',
  };
  final s = name.toLowerCase();
  for (final e in kinds.entries) {
    if (RegExp('\\b(?:${e.value})\\b').hasMatch(s)) return e.key;
  }
  return 'other';
}

/// The coming weekend days: when people have time to carry things.
List<DateTime> weekendDays(DateTime today, {int count = 4}) {
  final t = DateTime(today.year, today.month, today.day);
  return [for (var i = 1; i < 22; i++) DateTime(t.year, t.month, t.day + i)].where((d) => d.weekday >= DateTime.saturday).take(count).toList();
}
