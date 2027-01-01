import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';

/// Where a room that's being passed on stands, for the person leaving and for the host who is asked (moving_out.sql).
class Takeover {
  Takeover.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        title = j['title'] as String? ?? '',
        about = j['about'] as String? ?? '',
        photo = j['photo'] as String?,
        price = (j['price'] as num?)?.toInt() ?? 0,
        from = DateTime.tryParse('${j['from']}'),
        until = DateTime.tryParse('${j['until']}') ?? DateTime.now(),
        address = j['address'] as String? ?? '',
        mine = j['mine'] == true,
        asksHost = j['asks_host'] == true,
        landlord = j['landlord'] as String?,
        ownerId = j['owner_id'] as String? ?? '',
        name = j['name'] as String? ?? 'Plaza member',
        avatar = j['avatar'] as String?,
        state = j['state'] as String? ?? 'waiting';

  final String id, title, about, address, ownerId, name, state;
  final String? photo, landlord, avatar;
  final int price;
  final DateTime? from;
  final DateTime until;
  final bool mine, asksHost;
}

final takeoverProvider = FutureProvider.autoDispose.family<Takeover?, String>((ref, id) async {
  if (ref.watch(currentUserIdProvider) == null) return null;
  final r = await ref.watch(supabaseProvider).rpc('takeover', params: {'p_id': id}, get: true);
  return r is Map ? Takeover.fromJson(Map<String, dynamic>.from(r)) : null;
});

typedef Lodge = ({String id, String title, String place, String? photo});

/// Lodges of verified hosts here that fit the words: Plaza can ask those landlords itself.
final lodgesHereProvider = FutureProvider.autoDispose.family<List<Lodge>, String>((ref, words) async {
  if (words.trim().length < 3) return const [];
  final r = await ref.watch(supabaseProvider).rpc('lodges_here', params: {'p_words': words.trim()}, get: true) as List;
  return [for (final x in r.cast<Map>()) (id: '${x['id']}', title: '${x['title'] ?? ''}', place: '${x['place'] ?? ''}', photo: x['photo'] as String?)];
});
