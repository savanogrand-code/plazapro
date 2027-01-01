import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/data/models/models.dart';
import '../../core/motion/motion.dart';
import '../../core/motion/moves.dart';
import '../../core/motion/plaza_line.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import '../marketplace/market_screens.dart' show marketCategories;
import 'friday_data.dart';
import 'friday_widgets.dart';

/// The best deals on campus, all at once: Friday 6pm to Sunday 6pm.
class FridayScreen extends ConsumerWidget {
  const FridayScreen({super.key});

  void _lineUp(BuildContext context, WidgetRef ref) {
    if (ref.read(currentUserIdProvider) == null) {
      showSignInPrompt(context, 'Sign in to line up a deal');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => const LineUpSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drop = ref.watch(fridayProvider), f = drop.value;
    if (f == null || !f.on) {
      return Scaffold(
        appBar: PlazaBar(),
        body: drop.isLoading
            ? const PlazaLoader()
            : drop.hasError
            ? ErrorState(onRetry: () => ref.invalidate(fridayProvider))
            : EmptyState(icon: Icons.local_fire_department_outlined, title: 'No Friday Drop right now', message: 'There’s still plenty in the market.', action: 'See the market', onAction: () => context.go('/market')),
      );
    }
    final short = f.least - f.waiting;
    return Theme(
      data: postTheme(Theme.of(context), PostKind.drop),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: PlazaBar(backgroundColor: PostKind.drop.pop, foregroundColor: PColors.ink),
          bottomNavigationBar: SafeArea(
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(onPressed: () => _lineUp(context, ref), icon: const Icon(Icons.local_fire_department_rounded, size: 20), label: FittedBox(child: Text(f.live ? 'Line up a deal for next Friday' : 'Line up your deal'))),
                  ),
                ),
              ),
            ),
          ),
          body: PlazaRefresh(
            onRefresh: () => ref.refresh(fridayProvider.future),
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: PostKind.drop.pop,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    child: Column(children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(children: [
                          for (final (i, w) in const ['Friday ', 'Drop'].indexed) Enter(id: 'drop:$w', index: i * 3, rise: -40, child: Text(w, style: signFont(44))),
                        ]),
                      ),
                      const SizedBox(height: 4),
                      Text(f.live ? 'Open now. Ends in' : 'Opens Friday at 6pm', style: context.text.titleMedium?.copyWith(color: PColors.ink)),
                      const SizedBox(height: 16),
                      FittedBox(fit: BoxFit.scaleDown, child: DropClock(f, size: 38)),
                    ]),
                  ),
                ),
              ),
              if (f.live) ...[
                SliverToBoxAdapter(child: SectionHeader(f.deals.length == 1 ? '1 deal' : '${f.deals.length} deals')),
                if (f.deals.isEmpty)
                  const SliverToBoxAdapter(child: Padding(padding: PSpace.page, child: Text('These went fast. Come back next Friday.')))
                else
                  ListingGrid(items: [for (final d in f.deals) d.item], bottom: 24),
              ] else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text(f.waiting == 0 ? 'Be the first in line' : f.waiting == 1 ? '1 deal is waiting' : '${f.waiting} deals are waiting', style: context.text.headlineMedium),
                          const SizedBox(height: 6),
                          Text(
                            f.ready
                                ? 'Nobody sees the prices until it opens. Every deal is at least 10% off.'
                                : 'It opens once ${f.least} deals are lined up. $short more to go.',
                            style: context.text.bodyLarge,
                          ),
                          if (!f.ready) ...[
                            const SizedBox(height: 16),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: (f.waiting / f.least).clamp(0, 1)),
                              duration: motion(context, 700),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 14, backgroundColor: context.plaza.accentSoft, borderRadius: PRadius.all(8), semanticsLabel: 'Deals lined up'),
                            ),
                          ],
                          if (f.kinds.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            Wrap(spacing: 8, runSpacing: 8, children: [for (final k in f.kinds) Tag(marketCategories[k] ?? titleCase(k), tone: BadgeTone.accent)]),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              if (f.mine.isNotEmpty) ...[
                SliverToBoxAdapter(child: SectionHeader(f.live ? 'Yours for next Friday' : 'Yours in the line')),
                SliverToBoxAdapter(child: Padding(padding: PSpace.page, child: Column(children: [for (final m in f.mine) _Mine(m)]))),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Mine extends ConsumerWidget {
  const _Mine(this.m);
  final Lined m;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          leading: ClipRRect(borderRadius: PRadius.all(10), child: SizedBox.square(dimension: 48, child: NetImage(m.photo))),
          title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: m.ok ? DealPrice(price: m.deal, was: m.was, style: context.text.titleSmall) : const Text('Won’t open: it was sold, taken down, or costs less already'),
          trailing: IconButton(
            tooltip: 'Take it out',
            icon: const Icon(Icons.close_rounded),
            onPressed: () async {
              final say = ScaffoldMessenger.of(context);
              try {
                await ref.read(supabaseProvider).rpc('leave_line', params: {'p_post': m.id});
                ref.invalidate(fridayProvider);
                say.showSnackBar(const SnackBar(content: Text('Out of the line. It’s still in the market.')));
              } catch (_) {
                say.showSnackBar(const SnackBar(content: Text('That didn’t work. Check your connection and try again.')));
              }
            },
          ),
        ),
      );
}

final _myItemsProvider = FutureProvider.autoDispose<List<MarketItem>>((ref) async {
  final me = ref.watch(currentUserIdProvider);
  return me == null ? const [] : (await ref.watch(repoProvider).activeListingsOf(me)).whereType<MarketItem>().toList();
});

/// The Friday price for [off] percent, in round numbers that stay at or under it.
int dealFor(int price, int off) {
  final p = price * (100 - off) ~/ 100;
  final step = p >= 20000 ? 500 : p >= 2000 ? 100 : p >= 200 ? 10 : 1;
  return p < 1 ? 1 : p - p % step;
}

/// Choose one of your items, then how much you take off.
class LineUpSheet extends ConsumerStatefulWidget {
  const LineUpSheet({super.key});
  @override
  ConsumerState<LineUpSheet> createState() => _LineUpSheetState();
}

class _LineUpSheetState extends ConsumerState<LineUpSheet> {
  MarketItem? _item;
  double _off = 20;
  bool _busy = false;
  String? _problem;

  Future<void> _go() async {
    setState(() => (_busy = true, _problem = null));
    final say = ScaffoldMessenger.of(context);
    try {
      await ref.read(supabaseProvider).rpc('line_up', params: {'p_post': _item!.id, 'p_price': dealFor(_item!.price, _off.round())});
      ref.invalidate(fridayProvider);
      HapticFeedback.mediumImpact().ignore();
      if (mounted) Navigator.pop(context);
      say.showSnackBar(const SnackBar(content: Text('You’re in the line. Your deal opens Friday at 6pm.')));
    } catch (e) {
      if (mounted) setState(() => (_busy = false, _problem = e is PostgrestException && (e.hint ?? '').isNotEmpty ? e.message : 'That didn’t work. Check your connection and try again.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(_myItemsProvider), it = _item, deal = it == null ? 0 : dealFor(it.price, _off.round());
    return Theme(
      data: postTheme(Theme.of(context), PostKind.drop),
      child: Builder(
        builder: (context) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(it == null ? 'Which one?' : 'How much off?', style: signFont(25, color: context.colors.onSurface)),
            const SizedBox(height: 4),
            Text(it == null ? 'It stays in the market at its normal price until Friday.' : 'The deal runs Friday 6pm to Sunday 6pm, then the normal price is back.', style: context.text.bodyMedium),
            const SizedBox(height: 14),
            if (it == null)
              ...mine.when(
                loading: () => [const Skeleton(height: 64, radius: 14)],
                error: (_, _) => [ErrorState(onRetry: () => ref.invalidate(_myItemsProvider))],
                data: (all) => all.isEmpty
                    ? [
                        const Text('You have nothing in the market yet.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () {
                            final router = GoRouter.of(context);
                            Navigator.pop(context);
                            router.push('/create/item');
                          },
                          child: const Text('Sell an item'),
                        ),
                      ]
                    : [
                        for (final m in all)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              onTap: () => setState(() => _item = m),
                              leading: ClipRRect(borderRadius: PRadius.all(10), child: SizedBox.square(dimension: 48, child: NetImage(m.cover))),
                              title: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(naira(m.price)),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                      ],
              )
            else ...[
              Row(children: [
                ClipRRect(borderRadius: PRadius.all(14), child: SizedBox.square(dimension: 84, child: NetImage(it.cover))),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    DealPrice(price: deal, was: it.price, style: signFont(26, color: context.colors.onSurface)),
                  ]),
                ),
                const SizedBox(width: 10),
                OffSticker(percentOff(deal, it.price)),
              ]),
              const SizedBox(height: 10),
              Slider(
                value: _off,
                min: 10,
                max: 70,
                divisions: 12,
                label: '${_off.round()}% off',
                semanticFormatterCallback: (v) => '${v.round()} percent off',
                onChanged: _busy
                    ? null
                    : (v) {
                        if (v != _off) HapticFeedback.selectionClick().ignore();
                        setState(() => _off = v);
                      },
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: _busy ? null : () => setState(() => (_item = null, _problem = null)), child: const Text('Back'))),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: FilledButton(onPressed: _busy ? null : _go, child: FittedBox(child: Text(_busy ? 'Lining up…' : 'Line it up')))),
              ]),
            ],
            if (_problem != null) Padding(padding: const EdgeInsets.only(top: 12), child: Semantics(liveRegion: true, child: Text(_problem!, style: context.text.bodyMedium?.copyWith(color: context.colors.error)))),
          ]),
        ),
      ),
    );
  }
}
