import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/motion/moves.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/contact.dart';
import '../../core/utils/format.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/report.dart';
import '../../core/widgets/ui.dart';
import 'food_data.dart';
import '../../core/motion/plaza_line.dart';

String _fee(Kitchen k) => k.deliveryFee == 0 ? 'Free delivery' : 'Delivery ${naira(k.deliveryFee)}';

/// Shows what's in the order on every food page.
class _OrderBar extends ConsumerWidget {
  const _OrderBar();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(orderProvider).lines;
    if (lines.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton(
          onPressed: () => context.push('/food/order'),
          child: Text('See your order (${orderCount(lines)}) · ${naira(orderTotal(lines))}'),
        ),
      ),
    );
  }
}

class FoodScreen extends ConsumerStatefulWidget {
  const FoodScreen({super.key});
  @override
  ConsumerState<FoodScreen> createState() => _FoodState();
}

class _FoodState extends ConsumerState<FoodScreen> {
  String _text = '';

  @override
  Widget build(BuildContext context) {
    final words = _text.trim().toLowerCase();
    return Scaffold(
      appBar: PlazaBar(
        title: Text('Food', style: context.text.headlineMedium),
        actions: [
          TextButton.icon(onPressed: () => context.push('/food/mine'), icon: const Icon(Icons.storefront_outlined), label: const Text('My kitchen')),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: const _OrderBar(),
      body: PlazaRefresh(
        onRefresh: () => ref.refresh(kitchensProvider.future),
        child: ref.watch(kitchensProvider).when(
              loading: () => ListView(padding: const EdgeInsets.all(16), children: [for (var i = 0; i < 4; i++) const Padding(padding: EdgeInsets.only(bottom: 16), child: Skeleton(height: 200, radius: PRadius.lg))]),
              error: (_, _) => ErrorState(onRetry: () => ref.invalidate(kitchensProvider)),
              data: (all) {
                final list = [for (final k in all) if (words.isEmpty || '${k.name} ${k.food} ${k.place}'.toLowerCase().contains(words)) k];
                return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
                  if (all.isNotEmpty) SearchField(hint: 'Search kitchens and food…', onChanged: (v) => setState(() => _text = v)),
                  const SizedBox(height: 16),
                  if (list.isEmpty)
                    EmptyState(
                      icon: Icons.ramen_dining_outlined,
                      title: all.isEmpty ? 'No kitchens yet' : 'Nothing found',
                      message: all.isEmpty ? 'Do you cook? Register your kitchen and take orders.' : 'Try another word.',
                      action: all.isEmpty ? 'Register a kitchen' : null,
                      onAction: () => context.push('/food/mine'),
                    ),
                  for (final k in list) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 18), child: _KitchenCard(k)),
                ]);
              },
            ),
      ),
    );
  }
}

class _KitchenCard extends StatelessWidget {
  const _KitchenCard(this.k);
  final Kitchen k;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPost(context, '/food/${k.id}', k.id, k),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              height: 160,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                NetImage(k.photo, icon: Icons.ramen_dining_rounded),
                if (!k.open) const ColoredBox(color: Colors.black45, child: Center(child: Tag('Closed now', tone: BadgeTone.dark))),
                if (k.boosted) const Positioned(left: 12, top: 12, child: Tag('Featured', tone: BadgeTone.accent)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.name, style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (k.food.isNotEmpty) Text(k.food, style: context.text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text([if (k.place.isNotEmpty) k.place, _fee(k)].join(' · '), style: context.text.bodySmall),
              ]),
            ),
          ]),
        ),
      );
}

class KitchenScreen extends ConsumerWidget {
  const KitchenScreen({super.key, required this.id});
  final String id;

  Future<void> _add(BuildContext context, WidgetRef ref, Kitchen k, Dish d) async {
    final old = ref.read(orderProvider).kitchen;
    if (old != null && old.id != k.id) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Start a new order?'),
          content: Text('Your order from ${old.name} will be cleared. One order goes to one kitchen.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Keep it')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('New order')),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
    }
    var extras = const <Extra>[];
    if (d.extras.isNotEmpty) {
      final picked = await showModalBottomSheet<List<Extra>>(context: context, isScrollControlled: true, builder: (_) => _ExtrasSheet(d));
      if (picked == null || !context.mounted) return;
      extras = picked;
    }
    ref.read(orderProvider.notifier).add(k, d, extras);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(kitchenProvider(id)).orTapped(id).when(
        loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(kitchenProvider(id)))),
        data: (k) {
          if (k == null || k.status != 'active') {
            return Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.no_meals_outlined, title: "This kitchen isn't open", message: 'It may have closed or moved.'));
          }
          final menu = ref.watch(menuProvider(id));
          final canOrder = k.open && k.number != null;
          return Scaffold(
            bottomNavigationBar: const _OrderBar(),
            body: PlazaRefresh(
              onRefresh: () async {
                ref.invalidate(kitchenProvider(id));
                final _ = await ref.refresh(menuProvider(id).future);
              },
              child: CustomScrollView(slivers: [
                SliverAppBar(
                  leading: PlazaBar.wayOut(context),
                  expandedHeight: 220,
                  pinned: true,
                  actions: [
                    Builder(builder: (c) => IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share_rounded), onPressed: () => sharePlaza(c, path: '/food/${k.id}', text: '${k.name} on Plaza'))),
                    ReportButton(kind: 'food', id: k.id, ownerId: k.ownerId, name: k.name),
                  ],
                  flexibleSpace: FlexibleSpaceBar(background: NetImage(k.photo, icon: Icons.ramen_dining_rounded)),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  sliver: SliverList.list(children: [
                    Text(k.name, style: context.text.displaySmall),
                    const SizedBox(height: 4),
                    Text([if (k.food.isNotEmpty) k.food, if (k.place.isNotEmpty) k.place, _fee(k)].join(' · '), style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                    if (k.about.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(k.about, style: context.text.bodyLarge)),
                    if (!k.open) const Padding(padding: EdgeInsets.only(top: 14), child: Align(alignment: Alignment.centerLeft, child: Tag('Closed now. Check back later.', tone: BadgeTone.dark))),
                    ...menu.when(
                      loading: () => [const Padding(padding: EdgeInsets.all(40), child: PlazaLoader())],
                      error: (_, _) => [ErrorState(onRetry: () => ref.invalidate(menuProvider(id)))],
                      data: (dishes) => [
                        if (dishes.isEmpty) const EmptyState(icon: Icons.menu_book_outlined, title: 'No menu yet', message: 'This kitchen is still adding its food.'),
                        for (final c in foodCategories.entries)
                          if (dishes.any((d) => d.category == c.key)) ...[
                            Padding(padding: const EdgeInsets.fromLTRB(0, 24, 0, 8), child: Text(c.value, style: context.text.headlineSmall)),
                            for (final d in dishes.where((d) => d.category == c.key)) _DishRow(d, onAdd: canOrder && d.available ? () => _add(context, ref, k, d) : null),
                          ],
                      ],
                    ),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

class _DishRow extends ConsumerWidget {
  const _DishRow(this.d, {required this.onAdd});
  final Dish d;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = orderCount([for (final l in ref.watch(orderProvider).lines) if (l.dish.id == d.id) l]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        if (d.photo.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 14), child: SizedBox.square(dimension: 76, child: NetImage(d.photo, radius: PRadius.md, icon: Icons.ramen_dining_rounded))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.name, style: context.text.titleMedium),
            if (d.about.isNotEmpty) Text(d.about, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(d.available ? naira(d.price) : '${naira(d.price)} · finished', style: context.text.titleSmall?.copyWith(color: d.available ? context.plaza.accentText : context.plaza.muted)),
          ]),
        ),
        const SizedBox(width: 10),
        Semantics(
          label: 'Add ${d.name}',
          button: true,
          excludeSemantics: true,
          onTap: onAdd,
          child: FilledButton.tonal(onPressed: onAdd, style: FilledButton.styleFrom(minimumSize: const Size(64, 44), padding: const EdgeInsets.symmetric(horizontal: 14)), child: Text(n == 0 ? 'Add' : 'Add ($n)')),
        ),
      ]),
    );
  }
}

class _ExtrasSheet extends StatefulWidget {
  const _ExtrasSheet(this.d);
  final Dish d;
  @override
  State<_ExtrasSheet> createState() => _ExtrasState();
}

class _ExtrasState extends State<_ExtrasSheet> {
  final _on = <Extra>{};
  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.d.name, style: context.text.headlineSmall),
            Text('Want anything extra?', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
            const SizedBox(height: 8),
            for (final e in widget.d.extras)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _on.contains(e),
                onChanged: (v) => setState(() => v == true ? _on.add(e) : _on.remove(e)),
                title: Text(e.name),
                secondary: Text('+${naira(e.price)}', style: context.text.titleSmall),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(context, _on.toList()), child: Text('Add for ${naira(widget.d.price + _on.fold(0, (n, e) => n + e.price))}')),
          ]),
        ),
      );
}

class OrderScreen extends ConsumerStatefulWidget {
  const OrderScreen({super.key});
  @override
  ConsumerState<OrderScreen> createState() => _OrderState();
}

class _OrderState extends ConsumerState<OrderScreen> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController(), _note = TextEditingController();
  bool _delivery = true, _sent = false;

  @override
  void dispose() {
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(Kitchen k, List<OrderLine> lines) async {
    if (!_form.currentState!.validate()) return;
    final name = ref.read(myProfileProvider).value?.displayName ?? 'Plaza user';
    await openWhatsApp(context, k.number!, orderMessage(kitchen: k, lines: lines, name: name, address: _address.text, delivery: _delivery, note: _note.text));
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider), k = order.kitchen, lines = order.lines;
    if (k == null) {
      return Scaffold(
        appBar: PlazaBar(title: const Text('Your order')),
        body: EmptyState(icon: Icons.ramen_dining_outlined, title: 'Nothing here yet', message: 'Add something from a kitchen.', action: 'See kitchens', onAction: () => context.canPop() ? context.pop() : context.go('/food')),
      );
    }
    final food = orderTotal(lines), total = food + (_delivery ? k.deliveryFee : 0);
    Widget row(String a, String b, {bool big = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [Expanded(child: Text(a, style: big ? context.text.titleLarge : context.text.bodyLarge)), Text(b, style: big ? context.text.titleLarge : context.text.bodyLarge)]),
        );
    return Scaffold(
      appBar: PlazaBar(title: const Text('Your order')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: _sent
              ? Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => _send(k, lines), child: const Text('Send again'))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        ref.read(orderProvider.notifier).clear();
                        context.canPop() ? context.pop() : context.go('/food');
                      },
                      child: const Text('I sent it'),
                    ),
                  ),
                ])
              : FilledButton.icon(onPressed: () => _send(k, lines), icon: const Icon(Icons.chat_rounded), label: const Text('Order on WhatsApp')),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          Text(k.name, style: context.text.headlineSmall),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.dish.name, style: context.text.titleMedium),
                    if (l.extras.isNotEmpty) Text(l.extras.map((e) => e.name).join(', '), style: context.text.bodySmall),
                    Text(naira(l.total), style: context.text.titleSmall?.copyWith(color: context.plaza.accentText)),
                  ]),
                ),
                IconButton(tooltip: 'One less ${l.dish.name}', onPressed: () => ref.read(orderProvider.notifier).setCount(l, l.count - 1), icon: Icon(l.count == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded)),
                Text('${l.count}', style: context.text.titleMedium),
                IconButton(tooltip: 'One more ${l.dish.name}', onPressed: l.count >= 50 ? null : () => ref.read(orderProvider.notifier).setCount(l, l.count + 1), icon: const Icon(Icons.add_rounded)),
              ]),
            ),
          const Divider(height: 28),
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: true, label: Text('Deliver to me')), ButtonSegment(value: false, label: Text('I pick it up'))],
            selected: {_delivery},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _delivery = v.first),
          ),
          const SizedBox(height: 16),
          if (_delivery)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextFormField(
                controller: _address,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Where to?', hintText: 'Lodge and room number'),
                validator: (v) => _delivery && (v ?? '').trim().length < 3 ? 'Say where to bring it' : null,
              ),
            ),
          TextFormField(controller: _note, maxLength: 200, decoration: const InputDecoration(labelText: 'Note for the kitchen (optional)', hintText: 'Less pepper')),
          const SizedBox(height: 12),
          row('Food', naira(food)),
          if (_delivery) row('Delivery', k.deliveryFee == 0 ? 'Free' : naira(k.deliveryFee)),
          row('Total', naira(total), big: true),
          const SizedBox(height: 12),
          Text('This opens WhatsApp with your order written out. You agree and pay with the kitchen there, not in Plaza.', style: context.text.bodySmall),
        ]),
      ),
    );
  }
}
