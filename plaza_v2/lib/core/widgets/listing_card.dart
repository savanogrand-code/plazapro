import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/models/models.dart';
import '../providers.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import 'ui.dart';

void openListing(BuildContext context, Listing l) =>
    context.push(l.kind == ListingKind.housing ? '/housing/${l.id}' : '/market/${l.id}');

class SaveButton extends ConsumerWidget {
  const SaveButton(this.listing, {super.key, this.onImage = true});
  final Listing listing;
  final bool onImage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider).value?.contains('${listing.kind.name}:${listing.id}') ?? false;
    return Semantics(
      label: saved ? 'Remove from saved' : 'Save',
      button: true,
      child: Material(
        color: onImage ? Colors.white.withValues(alpha: .92) : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () async {
            if (ref.read(currentUserIdProvider) == null) return context.go('/welcome');
            try {
              await ref.read(favoritesProvider.notifier).toggle(listing);
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't update saved items")));
              }
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: AnimatedSwitcher(
              duration: PMotion.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                key: ValueKey(saved),
                size: 20,
                color: saved ? PColors.amber : (onImage ? PColors.ink : context.colors.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String priceLine(Listing l) =>
    l is HousingListing ? '${naira(l.price)} ${rentPeriodLabel(l.rentPeriod)}' : naira(l.price);

/// Vertical card used in grids and horizontal rails.
class ListingCard extends StatelessWidget {
  const ListingCard(this.listing, {super.key, this.width});
  final Listing listing;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final sold = l is MarketItem && l.isSold;
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: PRadius.all(PRadius.lg),
        onTap: () => openListing(context, l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 4 / 3.4,
            child: Stack(fit: StackFit.expand, children: [
              Hero(tag: 'cover-${l.id}', child: NetImage(l.cover, radius: PRadius.lg)),
              if (sold)
                ClipRRect(
                  borderRadius: PRadius.all(PRadius.lg),
                  child: Container(color: Colors.black.withValues(alpha: .45), alignment: Alignment.center,
                      child: const Tag('SOLD', tone: BadgeTone.dark)),
                ),
              Positioned(
                left: 10,
                top: 10,
                child: Wrap(spacing: 6, children: [
                  if (l.isFeatured) const Tag('Featured', tone: BadgeTone.accent, icon: Icons.bolt_rounded),
                  if (l.isVerified) const Tag('Verified', tone: BadgeTone.verified, icon: Icons.verified_rounded),
                ]),
              ),
              Positioned(right: 8, top: 8, child: SaveButton(l)),
            ]),
          ),
          const SizedBox(height: 10),
          Text(priceLine(l), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
          if (l.place != null) ...[
            const SizedBox(height: 2),
            Row(children: [
              Icon(Icons.place_outlined, size: 13, color: context.plaza.muted),
              const SizedBox(width: 3),
              Expanded(
                child: Text(l.place!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class ListingCardSkeleton extends StatelessWidget {
  const ListingCardSkeleton({super.key, this.width});
  final double? width;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(aspectRatio: 4 / 3.4, child: Skeleton(radius: PRadius.lg)),
          SizedBox(height: 10),
          Skeleton(width: 90),
          SizedBox(height: 6),
          Skeleton(width: 140, height: 12),
        ]),
      );
}

/// Responsive 2–4 column grid of listings as a sliver.
class ListingGrid extends StatelessWidget {
  const ListingGrid({super.key, required this.items, this.loading = false});
  final List<Listing> items;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w > 1100 ? 4 : w > 720 ? 3 : 2;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 20,
          crossAxisSpacing: 14,
          childAspectRatio: .72,
        ),
        delegate: SliverChildBuilderDelegate(
          (_, i) => loading ? const ListingCardSkeleton() : ListingCard(items[i]),
          childCount: loading ? cols * 3 : items.length,
        ),
      ),
    );
  }
}
