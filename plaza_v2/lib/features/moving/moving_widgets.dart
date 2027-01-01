import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/motion/motion.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/ui.dart';
import '../create/post_style.dart';
import '../home/home_cards.dart' show PostStrip;
import 'moving_data.dart';

/// A room in one picture: its best things together.
class SaleCard extends StatelessWidget {
  const SaleCard(this.s, {super.key, this.width});
  final MovingSale s;
  final double? width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Semantics(
          button: true,
          child: Press(
            child: Material(
              color: PostKind.moving.pop,
              borderRadius: PRadius.all(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openPost(context, '/sale/${s.id}', s.id, s),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: ClipRRect(borderRadius: PRadius.all(14), child: SalePhotos(s.photos)))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${s.things} · ${s.price}', maxLines: 1, overflow: TextOverflow.ellipsis, style: signFont(18)),
                      const SizedBox(height: 3),
                      Text([s.pickup, if (s.area.isNotEmpty) s.area].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// One to four photos that fill their box without a gap left over.
class SalePhotos extends StatelessWidget {
  const SalePhotos(this.photos, {super.key});
  final List<String> photos;

  @override
  Widget build(BuildContext context) {
    Widget pic(int i) => Expanded(child: NetImage(photos.elementAtOrNull(i), icon: Icons.inventory_2_rounded));
    const gap = SizedBox(width: 3, height: 3);
    final n = photos.length;
    if (n < 2) return NetImage(photos.firstOrNull, icon: Icons.inventory_2_rounded);
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      n == 4 ? Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [pic(0), gap, pic(3)])) : pic(0),
      gap,
      n == 2 ? pic(1) : Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [pic(1), gap, pic(2)])),
    ]);
  }
}

double saleCardHeight(BuildContext context) => 168 + 46 * MediaQuery.textScalerOf(context).scale(14) / 14;

void startSale(BuildContext context, WidgetRef ref) => ref.read(currentUserIdProvider) == null ? showSignInPrompt(context, 'Sign in to sell your things') : context.push('/sale/new');

/// On Home: rooms being cleared, and a way to clear yours.
class MovingRail extends ConsumerWidget {
  const MovingRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(movingFeedProvider).value?.items;
    if (all == null) return const SizedBox.shrink();
    final strip = PostStrip(kind: PostKind.moving, title: 'Moving out?', sub: 'Sell the whole room at once. One link, one pickup day.', action: 'Start', onTap: () => startSale(context, ref));
    if (all.isEmpty) return strip;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('Moving out sales', action: 'See all', onAction: () => context.push('/sale')),
      SizedBox(
        height: saleCardHeight(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: PSpace.page,
          itemCount: all.length.clamp(0, 10),
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) => Enter(id: 'sale:${all[i].id}', index: i, child: SaleCard(all[i], width: 256)),
        ),
      ),
      if (all.length < 4) Transform.translate(offset: const Offset(0, -14), child: strip),
    ]);
  }
}

/// On an item's page: it's one of many things from the same room.
class PartOfSale extends ConsumerWidget {
  const PartOfSale(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(movingByIdProvider(id)).value;
    if (s == null || !s.live) return const SizedBox.shrink();
    return Press(
      child: Material(
        color: PostKind.moving.pop,
        borderRadius: PRadius.all(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/sale/$id'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              ClipRRect(borderRadius: PRadius.all(10), child: SizedBox(width: 62, height: 52, child: SalePhotos(s.photos))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Part of a moving out sale', style: context.text.titleMedium?.copyWith(color: PColors.ink)),
                  Text('${s.left > 1 ? 'See all ${s.left} things' : 'See the sale'} · pickup ${dayName(s.day)}', style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: PColors.ink),
            ]),
          ),
        ),
      ),
    );
  }
}
