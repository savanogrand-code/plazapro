import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestList;
import '../../core/campus.dart';
import '../../core/data/models/models.dart' show isBoosted;
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/utils/format.dart';

const serviceCategories = {
  null: 'All',
  'barbering': 'Barbing', 'braiding': 'Hair', 'makeup': 'Makeup', 'tailoring': 'Tailoring', 'phoneRepairs': 'Repairs', //
  'graphicDesign': 'Design', 'photography': 'Photos', 'baking': 'Cakes', 'tutoring': 'Tutoring',
};

typedef ServicePackage = ({String title, int price, String about});

class Service {
  Service.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        ownerId = j['provider_id'] as String,
        ownerName = j['provider_name'] as String? ?? 'Plaza member',
        ownerAvatar = j['provider_avatar'] as String?,
        verified = j['is_provider_verified'] == true,
        boosted = isBoosted(j),
        title = j['title'] as String? ?? 'Service',
        about = j['description'] as String? ?? '',
        category = j['category'] as String? ?? '',
        price = (j['starting_price'] as num?)?.toInt() ?? 0,
        place = j['location'] as String? ?? '',
        delivery = j['delivery_type'] as String? ?? '',
        phone = j['phone'] as String?,
        whatsapp = j['whatsapp'] as String?,
        status = j['status'] as String? ?? 'active',
        // The old app put the same stock picture on every service
        photos = [for (final p in j['portfolio_photos'] as List? ?? const []) if (p is String && !p.contains('unsplash.com')) p],
        packages = [
          for (final p in j['packages'] as List? ?? const [])
            if (p is Map && '${p['title'] ?? ''}'.trim().isNotEmpty) (title: '${p['title']}', price: (p['price'] as num?)?.toInt() ?? 0, about: '${p['description'] ?? ''}'),
        ];

  final String id, ownerId, ownerName, title, about, category, place, delivery, status;
  final String? ownerAvatar, phone, whatsapp;
  final bool verified, boosted;
  final int price;
  final List<String> photos;
  final List<ServicePackage> packages;

  String get kind => serviceCategories[category] ?? titleCase(category);
}

typedef ServiceQuery = ({String? category, String text});

final servicesProvider = AsyncNotifierProvider.autoDispose.family<FeedNotifier<Service>, Feed<Service>, ServiceQuery>((q) => FeedNotifier((ref) {
      final campus = ref.watch(campusProvider.select((c) => c.id));
      final db = ref.watch(supabaseProvider);
      final search = q.text.trim().isNotEmpty;
      return (name: search ? null : 'services.$campus.${q.category ?? 'all'}', rows: (from) {
        var find = search
            ? db.rpc<PostgrestList>('service_search', params: {'p_campus': campus, 'p_words': q.text}, get: true)
            : db.from('campus_services').select().eq('campus_id', campus).eq('status', 'active');
        if (q.category != null) find = find.eq('category', q.category!);
        return search ? find.range(from, from + feedPage - 1) : find.order('boosted_at', ascending: false).order('created_at', ascending: false).order('id').range(from, from + feedPage - 1);
      });
    }, read: Service.fromJson, id: (s) => s.id, owner: (s) => s.ownerId));
