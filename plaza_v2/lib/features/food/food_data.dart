import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/campus.dart';
import '../../core/data/models/models.dart' show isBoosted;
import '../../core/providers.dart';
import '../../core/seen.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';

const foodCategories = {'rice': 'Rice and pasta', 'soups': 'Soups and swallow', 'grills': 'Grills and shawarma', 'bakes': 'Pastries', 'drinks': 'Drinks', 'other': 'Snacks and more'};

/// The first app saved a few other words for the same things.
String foodCategory(String? raw) => switch (raw?.toLowerCase()) {
      final c? when foodCategories.containsKey(c) => c,
      'shawarma' => 'grills',
      'pastries' => 'bakes',
      _ => 'other',
    };

class Kitchen {
  Kitchen.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String? ?? 'Kitchen',
        place = j['lodge_name'] as String? ?? '',
        food = j['specialty'] as String? ?? '',
        about = j['bio'] as String? ?? '',
        photo = j['avatar_url'] as String? ?? '',
        whatsapp = j['whatsapp_number'] as String?,
        ownerId = j['user_id'] as String?,
        deliveryFee = (j['delivery_fee'] as num?)?.toInt() ?? 0,
        open = j['is_open_now'] as bool? ?? true,
        boosted = isBoosted(j),
        status = j['status'] as String? ?? 'pending_approval';
  final String id, name, place, food, about, photo, status;
  final String? whatsapp, ownerId;
  final int deliveryFee;
  final bool open, boosted;

  String? get number => intlNumber(whatsapp);
}

typedef Extra = ({String name, int price});

class Dish {
  Dish.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        kitchenId = j['kitchen_id'] as String,
        name = j['name'] as String? ?? 'Dish',
        about = j['description'] as String? ?? '',
        price = (j['price'] as num?)?.toInt() ?? 0,
        photo = j['photo_url'] as String? ?? '',
        category = foodCategory(j['category'] as String?),
        available = j['is_available'] as bool? ?? true,
        extras = [
          for (final e in j['extra_options'] as List? ?? const [])
            if (e is Map && '${e['name'] ?? ''}'.trim().isNotEmpty) (name: '${e['name']}', price: (e['price'] as num?)?.toInt() ?? 0),
        ];
  final String id, kitchenId, name, about, photo, category;
  final int price;
  final bool available;
  final List<Extra> extras;
}

final kitchensProvider = AsyncNotifierProvider.autoDispose<SeenNotifier<List<Kitchen>>, List<Kitchen>>(() => SeenNotifier((ref, first) async {
      final campus = ref.watch(campusProvider.select((c) => c.id));
      final db = ref.watch(supabaseProvider);
      final gone = await ref.watch(blockedProvider.future);
      return first(
        'kitchens.$campus',
        () => db.from('kitchen_chefs').select().eq('campus_id', campus).eq('status', 'active').order('boosted_at', ascending: false).order('is_open_now', ascending: false).order('name').limit(100),
        (rows) => [for (final r in rows as List) Kitchen.fromJson(r as Map<String, dynamic>)].where((k) => !gone.contains(k.ownerId)).toList(),
      );
    }));

final kitchenProvider = FutureProvider.autoDispose.family<Kitchen?, String>((ref, id) async {
  final r = await ref.watch(supabaseProvider).from('kitchen_chefs').select().eq('id', id).maybeSingle();
  return r == null ? null : Kitchen.fromJson(r);
});

/// Every dish of a kitchen, also the ones that are finished for today.
final menuProvider = FutureProvider.autoDispose.family<List<Dish>, String>((ref, id) async {
  final rows = await ref.watch(supabaseProvider).from('food_items').select().eq('kitchen_id', id).order('created_at');
  return rows.map(Dish.fromJson).toList();
});

final myKitchenProvider = FutureProvider.autoDispose<Kitchen?>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  if (me == null) return null;
  final campus = ref.watch(campusProvider.select((c) => c.id));
  final r = await ref.watch(supabaseProvider).from('kitchen_chefs').select().eq('user_id', me).eq('campus_id', campus).limit(1).maybeSingle();
  return r == null ? null : Kitchen.fromJson(r);
});

class OrderLine {
  const OrderLine(this.dish, this.extras, this.count);
  final Dish dish;
  final List<Extra> extras;
  final int count;
  int get total => (dish.price + extras.fold<int>(0, (n, e) => n + e.price)) * count;
  bool sameAs(Dish d, List<Extra> x) => d.id == dish.id && x.length == extras.length && x.every(extras.contains);
}

typedef FoodOrder = ({Kitchen? kitchen, List<OrderLine> lines});

/// What the person wants from one kitchen. Kept while the app is open.
class OrderNotifier extends Notifier<FoodOrder> {
  @override
  FoodOrder build() => (kitchen: null, lines: const []);

  /// Adding from another kitchen starts a new order, because each kitchen cooks and delivers its own.
  void add(Kitchen k, Dish d, List<Extra> extras, [int count = 1]) {
    final old = state.kitchen?.id == k.id ? state.lines : const <OrderLine>[];
    final has = old.any((l) => l.sameAs(d, extras));
    state = (kitchen: k, lines: [for (final l in old) l.sameAs(d, extras) ? OrderLine(l.dish, l.extras, l.count + count) : l, if (!has) OrderLine(d, extras, count)]);
  }

  void setCount(OrderLine line, int count) {
    final lines = [for (final l in state.lines) if (l != line) l else if (count > 0) OrderLine(l.dish, l.extras, count)];
    state = (kitchen: lines.isEmpty ? null : state.kitchen, lines: lines);
  }

  void clear() => state = (kitchen: null, lines: const []);
}

final orderProvider = NotifierProvider<OrderNotifier, FoodOrder>(OrderNotifier.new);
int orderCount(List<OrderLine> lines) => lines.fold(0, (n, l) => n + l.count);
int orderTotal(List<OrderLine> lines) => lines.fold(0, (n, l) => n + l.total);

/// The message the kitchen gets on WhatsApp.
String orderMessage({required Kitchen kitchen, required List<OrderLine> lines, required String name, required String address, required bool delivery, String note = ''}) {
  final food = orderTotal(lines), fee = delivery ? kitchen.deliveryFee : 0;
  return [
    'Hello ${kitchen.name}, I want to order from Plaza:',
    '',
    for (final l in lines) '${l.count} x ${l.dish.name}${l.extras.isEmpty ? '' : ' + ${l.extras.map((e) => e.name).join(', ')}'} = ${naira(l.total)}',
    '',
    if (delivery) 'Delivery: ${fee == 0 ? 'free' : naira(fee)}',
    'Total: ${naira(food + fee)}',
    '',
    'Name: $name',
    delivery ? 'Bring it to: ${address.trim()}' : 'I will pick it up',
    if (note.trim().isNotEmpty) 'Note: ${note.trim()}',
    '',
    'Is it available? How do I pay?',
  ].join('\n');
}
