import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/data/models/models.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../create/post_style.dart';
import 'friday_data.dart';

/// Counts down to the next change. The number that changes drops in; people who turned motion off just see it change.
class DropClock extends StatefulWidget {
  const DropClock(this.drop, {super.key, this.size = 30});
  final FridayDrop drop;
  final double size;
  @override
  State<DropClock> createState() => _DropClockState();
}

class _DropClockState extends State<DropClock> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.drop.left, s = widget.size;
    return Semantics(
      label: '${widget.drop.live ? 'Ends' : 'Opens'} in ${clockWords(left)}',
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, (n, unit)) in clockParts(left).indexed) ...[
            if (i > 0) SizedBox(width: s * .22),
            Container(
              width: s * 1.75,
              padding: EdgeInsets.symmetric(vertical: s * .26),
              decoration: BoxDecoration(color: PColors.ink, borderRadius: PRadius.all(s * .36)),
              child: Column(children: [
                ClipRect(
                  child: AnimatedSwitcher(
                    duration: motion(context, 260),
                    transitionBuilder: (child, a) => SlideTransition(position: Tween(begin: const Offset(0, -.9), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: FadeTransition(opacity: a, child: child)),
                    child: Text('$n'.padLeft(2, '0'), key: ValueKey(n), style: signFont(s, color: Colors.white, height: 1.15)),
                  ),
                ),
                Text(unit, style: TextStyle(color: PostKind.drop.pop, fontSize: s * .38, fontWeight: FontWeight.w700)),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

/// A sticker with what you save.
class OffSticker extends StatelessWidget {
  const OffSticker(this.off, {super.key});
  final int off;
  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: -.08,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: PostKind.drop.pop, borderRadius: PRadius.all(8), border: Border.all(color: PColors.ink, width: 1.5)),
          child: Text('$off% off', style: signFont(14)),
        ),
      );
}

/// "₦18,000" with the old price crossed out next to it.
class DealPrice extends StatelessWidget {
  const DealPrice({super.key, required this.price, required this.was, this.style});
  final int price, was;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Semantics(
        label: '${naira(price)}, was ${naira(was)}',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(naira(price), style: style),
            const SizedBox(width: 6),
            Text(naira(was), style: context.text.bodySmall?.copyWith(decoration: TextDecoration.lineThrough)),
          ]),
        ),
      );
}

/// The price on a card. Items in an open Friday Drop show their deal; everything else its own price.
class CardPrice extends ConsumerWidget {
  const CardPrice(this.l, {super.key});
  final Listing l;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final d = l is MarketItem && l.status == 'active' ? ref.watch(dealProvider(l.id)) : null;
    // One line always: "₦350,000 for 11 months" gets smaller on a narrow card, it doesn't push the words below out
    return d == null ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(priceLine(l), style: style, maxLines: 1)) : DealPrice(price: d.price, was: d.was, style: style);
  }
}

class CardDealSticker extends ConsumerWidget {
  const CardDealSticker(this.l, {super.key});
  final Listing l;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = l is MarketItem && l.status == 'active' ? ref.watch(dealProvider(l.id)) : null;
    return d == null ? const SizedBox.shrink() : OffSticker(d.off);
  }
}

/// On Home: the clock, and once it's open the best deals. Nothing while an admin keeps it off.
class FridayRail extends ConsumerWidget {
  const FridayRail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(fridayProvider).value;
    if (f == null || !f.on) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
        child: Semantics(
          button: true,
          child: Press(
            child: Material(
              color: PostKind.drop.pop,
              borderRadius: PRadius.all(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/friday'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(spacing: 14, runSpacing: 12, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('Friday Drop', style: signFont(23)),
                      const SizedBox(height: 3),
                      Text(f.live ? '${f.deals.length} deals are open. Ends in' : 'Deals open Friday at 6pm', style: context.text.bodyMedium?.copyWith(color: PColors.ink)),
                    ]),
                    DropClock(f, size: 24),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      if (f.live && f.deals.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: SizedBox(
            height: 164 + 72 * MediaQuery.textScalerOf(context).scale(14) / 14,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: PSpace.page,
              itemCount: f.deals.length.clamp(0, 12),
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => Enter(id: 'deal:${f.deals[i].item.id}', index: i, child: ListingCard(f.deals[i].item, width: 156)),
            ),
          ),
        ),
    ]);
  }
}
