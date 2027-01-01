import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';

/// A market item at its Friday price (moving_out.sql).
class Deal {
  Deal.fromJson(Map<String, dynamic> j)
      : item = MarketItem.fromJson(j),
        price = (j['deal'] as num?)?.toInt() ?? 0,
        was = (j['was'] as num?)?.toInt() ?? 0;
  final MarketItem item;
  final int price, was;
  int get off => percentOff(price, was);
}

/// Rounded down, so the badge never promises more than the price gives.
int percentOff(int price, int was) => was <= 0 ? 0 : max(0, ((was - price) * 100) ~/ was);

typedef Lined = ({String id, String title, String? photo, int deal, int was, bool ok});

class FridayDrop {
  FridayDrop.fromJson(Map<String, dynamic> j)
      : on = j['on'] == true,
        live = j['live'] == true,
        ready = j['ready'] == true,
        opens = DateTime.tryParse('${j['opens']}') ?? DateTime.now(),
        ends = DateTime.tryParse('${j['ends']}'),
        ahead = (DateTime.tryParse('${j['now']}') ?? DateTime.now()).difference(DateTime.now()),
        least = (j['least'] as num?)?.toInt() ?? 10,
        waiting = (j['waiting'] as num?)?.toInt() ?? 0,
        sellers = (j['sellers'] as num?)?.toInt() ?? 0,
        kinds = [for (final k in j['kinds'] as List? ?? const []) '$k'],
        deals = [for (final d in j['deals'] as List? ?? const []) Deal.fromJson(Map<String, dynamic>.from(d as Map))],
        mine = [
          for (final m in (j['mine'] as List? ?? const []).cast<Map>())
            (id: '${m['id']}', title: '${m['title'] ?? ''}', photo: m['photo'] as String?, deal: (m['deal'] as num?)?.toInt() ?? 0, was: (m['was'] as num?)?.toInt() ?? 0, ok: m['ok'] == true),
        ];

  final bool on, live, ready;
  final DateTime opens;
  final DateTime? ends;

  /// How far the server's clock is ahead of this phone's. Everyone counts down to the same moment.
  final Duration ahead;
  final int least, waiting, sellers;
  final List<String> kinds;
  final List<Deal> deals;
  final List<Lined> mine;

  /// The next moment something changes: it ends, or the next one opens.
  DateTime get next => live && ends != null ? ends! : opens;
  Duration get left {
    final d = next.difference(DateTime.now().add(ahead));
    return d.isNegative ? Duration.zero : d;
  }
}

/// Null when this server doesn't have the Friday Drop. Asks again by itself the moment one opens or ends.
final fridayProvider = FutureProvider<FridayDrop?>((ref) async {
  final campus = ref.watch(repoProvider).campusId;
  ref.watch(currentUserIdProvider);
  final r = await ref.watch(supabaseProvider).rpc('friday_drop', params: {'p_campus': campus}, get: true);
  if (r is! Map) return null;
  final f = FridayDrop.fromJson(Map<String, dynamic>.from(r));
  if (f.on && f.left < const Duration(hours: 12)) {
    // Not every phone in the same second
    final t = Timer(f.left + Duration(milliseconds: 400 + Random().nextInt(2600)), ref.invalidateSelf);
    ref.onDispose(t.cancel);
  }
  return f;
});

/// The Friday price of an item, while the drop is open.
final dealProvider = Provider.family<Deal?, String>((ref, id) {
  final f = ref.watch(fridayProvider).value;
  return f == null || !f.live ? null : f.deals.where((d) => d.item.id == id && d.item.status == 'active').firstOrNull;
});

/// 2 days, 5 hours … as the boxes of the clock show it.
List<(int, String)> clockParts(Duration d) => [
      if (d.inDays > 0) (d.inDays, d.inDays == 1 ? 'day' : 'days'),
      (d.inHours % 24, 'hrs'),
      (d.inMinutes % 60, 'min'),
      if (d.inDays == 0) (d.inSeconds % 60, 'sec'),
    ];

String clockWords(Duration d) => d.inDays > 0
    ? '${d.inDays} ${d.inDays == 1 ? 'day' : 'days'} and ${d.inHours % 24} hours'
    : d.inHours > 0
    ? '${d.inHours} hours and ${d.inMinutes % 60} minutes'
    : '${d.inMinutes} minutes';
