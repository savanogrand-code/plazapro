import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/feed.dart';
import '../../core/motion/celebrate.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';
import '../../core/motion/plaza_line.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/person_menu.dart' show contactProblem;
import '../../core/widgets/report.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../create/post_signs.dart';
import '../create/post_style.dart';
import '../marketplace/market_screens.dart' show marketFeedProvider;
import 'moving_data.dart';
import 'moving_widgets.dart';

/// Every room being cleared on this campus.
class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(movingFeedProvider), wide = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: PlazaBar(title: Text('Moving out sales', style: context.text.headlineMedium)),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: PostKind.moving.pop,
        foregroundColor: PColors.ink,
        onPressed: () => startSale(context, ref),
        icon: const Icon(Icons.inventory_2_rounded),
        label: const Text('Sell my room’s things'),
      ),
      body: PlazaRefresh(
        onRefresh: () => ref.refresh(movingFeedProvider.future),
        child: MoreOnScroll(
          onMore: () => ref.read(movingFeedProvider.notifier).more(),
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Text('People who are leaving sell everything at once. Take one thing or the whole room.', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
              ),
            ),
            ...feed.when(
              loading: () => [const SliverToBoxAdapter(child: Padding(padding: PSpace.page, child: Column(children: [Skeleton(height: 210, radius: 20), SizedBox(height: 12), Skeleton(height: 210, radius: 20)])))],
              error: (_, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(movingFeedProvider)))],
              data: (f) => f.items.isEmpty && !f.more
                  ? [const SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.inventory_2_outlined, title: 'Nobody is moving out right now', message: 'Leaving soon? Put up everything in your room with one link.'))]
                  : [
                      SliverPadding(
                        padding: PSpace.page,
                        sliver: SliverGrid.builder(
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: wide > 1000 ? 3 : wide > 620 ? 2 : 1, mainAxisExtent: saleCardHeight(context) + 20, mainAxisSpacing: 12, crossAxisSpacing: 12),
                          itemCount: f.items.length,
                          itemBuilder: (_, i) => Enter(id: 'salelist:${f.items[i].id}', index: i, child: SaleCard(f.items[i])),
                        ),
                      ),
                      FeedEnd(f, onRetry: () => ref.read(movingFeedProvider.notifier).more(again: true)),
                    ],
            ),
          ]),
        ),
      ),
    );
  }
}

/// One room: everything in it, when to come, and a way to take it all.
class SalePage extends ConsumerStatefulWidget {
  const SalePage({super.key, required this.id});
  final String id;
  @override
  ConsumerState<SalePage> createState() => _SalePageState();
}

class _SalePageState extends ConsumerState<SalePage> {
  bool _busy = false;
  String get id => widget.id;

  void _reload() {
    ref.invalidate(movingByIdProvider(id));
    ref.invalidate(movingFeedProvider);
    ref.invalidate(myMovingProvider);
    ref.invalidate(marketFeedProvider);
    ref.invalidate(myListingsProvider);
  }

  Future<void> _takeAll(MovingSale s) async {
    if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to chat ${s.first}');
    final say = ScaffoldMessenger.of(context), router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      final chat = await ref.read(supabaseProvider).rpc('ask_for_all', params: {'p_id': id});
      ref.invalidate(movingByIdProvider(id));
      router.push('/chats/$chat').ignore();
    } catch (e) {
      say.showSnackBar(SnackBar(content: Text(e is PostgrestException && (e.hint ?? '').isNotEmpty ? e.message : contactProblem(e, 'That didn’t work. Check your connection and try again.'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _end(String left, String done) async {
    final say = ScaffoldMessenger.of(context);
    try {
      await ref.read(supabaseProvider).rpc('end_moving', params: {'p_id': id, 'p_left': left});
      if (mounted) {
        _reload();
        if (left == 'sold') celebrate(context, 'All gone!', color: PostKind.moving.pop);
      }
      say.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      say.showSnackBar(const SnackBar(content: Text('That didn’t work. Check your connection and try again.')));
    }
  }

  void _manage() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (c) {
          Widget row(IconData icon, String title, String sub, VoidCallback run) => ListTile(
                leading: Icon(icon),
                title: Text(title),
                subtitle: Text(sub),
                onTap: () {
                  Navigator.pop(c);
                  run();
                },
              );
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                row(Icons.add_box_outlined, 'Add another thing', 'It joins this sale', () => context.push('/create/item?sale=$id')),
                row(Icons.edit_calendar_outlined, 'Change the details', 'Pickup day, place and the price for everything', () => context.push('/sale/$id/edit')),
                row(Icons.done_all_rounded, 'Someone took everything', 'Marks every thing as sold', () => _end('sold', 'Marked as sold')),
                row(Icons.storefront_outlined, 'End the sale, keep the things up', 'They stay in the market one by one', () => _end('keep', 'The sale has ended. Your things are still in the market.')),
                row(Icons.visibility_off_outlined, 'End it and take everything down', 'Nobody can see the things any more', () => _end('down', 'Everything is down')),
              ]),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) => ref.watch(movingByIdProvider(id)).orTapped(id).when(
        loading: () => Scaffold(appBar: PlazaBar(), body: const PlazaLoader()),
        error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(movingByIdProvider(id)))),
        data: (s) => s == null
            ? Scaffold(
                appBar: PlazaBar(),
                body: EmptyState(icon: Icons.inventory_2_outlined, title: 'This sale is over', message: 'Everything went, or the day has passed.', action: 'See the market', onAction: () => context.go('/market')),
              )
            : _page(context, s),
      );

  Widget _page(BuildContext context, MovingSale s) {
    final mine = s.userId == ref.watch(currentUserIdProvider), off = s.allPrice == null ? 0 : s.total - s.allPrice!;
    final text = '${s.first} is moving out: ${s.things}${s.names.isEmpty ? '' : ' (${s.names.take(3).join(', ')}${s.left > 3 ? '…' : ''})'}, pickup ${dayName(s.day)}. See everything on Plaza';
    Widget share(BuildContext c, {bool big = false}) => big
        ? FilledButton.icon(onPressed: () => sharePlaza(c, path: '/sale/$id', text: text), icon: const Icon(Icons.ios_share_rounded, size: 20), label: const Text('Share'))
        : IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share_rounded), onPressed: () => sharePlaza(c, path: '/sale/$id', text: text));
    final Widget? bar = !s.live
        ? null
        : mine
        ? Row(children: [Expanded(child: OutlinedButton(onPressed: _manage, child: const Text('Manage'))), const SizedBox(width: 12), Expanded(child: Builder(builder: (c) => share(c, big: true)))])
        : s.left == 0
        ? null
        : FilledButton.icon(
            onPressed: _busy ? null : () => _takeAll(s),
            icon: Icon(s.asked ? Icons.chat_bubble_outline_rounded : Icons.inventory_2_rounded, size: 20),
            label: FittedBox(child: Text(s.asked ? 'Open the chat' : s.left == 1 ? 'I’ll take it' : 'I’ll take everything')),
          );
    return Theme(
      data: postTheme(Theme.of(context), PostKind.moving),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: PlazaBar(
            backgroundColor: PostKind.moving.pop,
            foregroundColor: PColors.ink,
            actions: [if (s.live) Builder(builder: share), ReportButton(kind: 'moving', id: s.id, ownerId: s.userId)],
          ),
          bottomNavigationBar: bar == null ? null : SafeArea(child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: SizedBox(width: double.infinity, child: bar))))),
          body: PlazaRefresh(
            onRefresh: () => ref.refresh(movingByIdProvider(id).future),
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: PostKind.moving.pop,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 26),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: MovingBox(photos: [for (final p in s.photos) NetImage(p)], day: dayName(s.day), count: s.left, price: s.left == 0 ? '' : s.price.replaceFirst('₦', '')),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (s.state == 'down') const _Note('Our team took this sale down. Contact support if you think that’s wrong.'),
                        if (s.state == 'closed') const _Note('This sale has ended. People can’t see it any more.'),
                        if (s.state == 'over') const _Note('The pickup day has passed, so people can’t see this page any more. What’s left is still in the market.'),
                        Semantics(header: true, child: Text(mine ? 'Your moving out sale' : '${s.first} is moving out', style: context.text.headlineMedium)),
                        const SizedBox(height: 6),
                        Text([if (s.left > 0) '${s.things} left' else 'Everything is gone', if (s.sold > 0 && s.left > 0) '${s.sold} sold'].join(' · '), style: context.text.titleMedium?.copyWith(color: context.plaza.accentText)),
                        const SizedBox(height: 14),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          Tag(s.live ? 'Pickup ${dayName(s.day)}, ${daysUntil(s.day)}' : 'Pickup was ${dayName(s.day)}', icon: Icons.event_rounded, tone: BadgeTone.accent),
                          if (s.area.isNotEmpty) Tag(s.area, icon: Icons.place_outlined),
                        ]),
                        if (off > 0) ...[
                          const SizedBox(height: 16),
                          Pop(
                            first: true,
                            from: .9,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: PRadius.all(16)),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text('Everything for ${naira(s.allPrice!)}', style: signFont(22, color: context.colors.onSurface)),
                                    const SizedBox(height: 2),
                                    Text('${naira(off)} less than one by one', style: context.text.bodyMedium),
                                  ]),
                                ),
                                Icon(Icons.local_offer_rounded, size: 34, color: context.plaza.accentText),
                              ]),
                            ),
                          ),
                        ],
                        if (s.note.isNotEmpty) ...[const SizedBox(height: 16), Text(s.note, style: context.text.bodyLarge)],
                        const SizedBox(height: 14),
                        if (!mine)
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              onTap: () => context.push('/people/${s.userId}'),
                              leading: Avatar(url: s.photo, initials: s.name.isEmpty ? '·' : s.name[0].toUpperCase()),
                              title: Row(children: [
                                Flexible(child: Text(s.name, style: context.text.titleMedium, overflow: TextOverflow.ellipsis)),
                                if (s.verified) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.verified_rounded, size: 16, color: context.plaza.verified)),
                              ]),
                              subtitle: const Text('See things before you pay'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          )
                        else if (s.asks > 0)
                          Text(s.asks == 1 ? '1 person asked for everything' : '${s.asks} people asked for everything', style: context.text.titleSmall),
                      ]),
                    ),
                  ),
                ),
              ),
              if (s.items.isEmpty && s.left > 0)
                const ListingGrid(items: [], loading: true, bottom: 24)
              else if (s.items.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SectionHeader('Take just one')),
                ListingGrid(items: s.items, bottom: 32),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.plaza.sunken, borderRadius: PRadius.all(14)),
        child: Text(text, style: context.text.bodyMedium),
      );
}
