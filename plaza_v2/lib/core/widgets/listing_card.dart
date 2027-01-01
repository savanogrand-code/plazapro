import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../front.dart';
import '../data/models/models.dart';
import '../providers.dart';
import '../tapped.dart';
import '../theme/theme.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';
import '../video/tour.dart';
import 'ui.dart';
import 'sign_in_prompt.dart';
import 'package:flutter/services.dart';
import '../motion/motion.dart';
import '../../features/friday/friday_widgets.dart';

void openListing(BuildContext context, Listing l) => openPost(context, '/${l.kind == ListingKind.housing ? 'housing' : 'market'}/${l.id}', l.id, l);

class SaveButton extends ConsumerStatefulWidget {
  const SaveButton(this.listing, {super.key, this.onImage = true});
  final Listing listing;
  final bool onImage;
  @override
  ConsumerState<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<SaveButton> {
  bool _tapped = false; // hearts that were saved before don't burst when the page opens

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing, onImage = widget.onImage;
    final saved = ref.watch(favoritesProvider).value?.contains('${listing.kind.name}:${listing.id}') ?? false;
    Future<void> toggle() async {
      if (ref.read(currentUserIdProvider) == null) return showSignInPrompt(context, 'Sign in to save listings');
      _tapped = true;
      if (!saved) HapticFeedback.lightImpact().ignore();
      try {
        await ref.read(favoritesProvider.notifier).toggle(listing);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't update saved items")));
        }
      }
    }

    onFrontAsk(context, ref, 'save:${listing.id}', toggle);
    return Semantics(
      label: saved ? 'Remove from saved' : 'Save',
      button: true,
      child: Listener(
        onPointerDown: Press.keep,
        child: Material(
        color: onImage ? Colors.white.withValues(alpha: .92) : Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: toggle,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: HeartPop(
              on: saved,
              tapped: _tapped,
              child: Icon(
                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 18,
                color: saved ? PColors.amber : (onImage ? PColors.ink : context.colors.onSurface),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

String priceLine(Listing l) =>
    l is HousingListing ? '${naira(l.price)} ${periodOf(l)}' : naira(l.price);

/// Vertical card used in grids and horizontal rails.
class ListingCard extends StatelessWidget {
  const ListingCard(this.listing, {super.key, this.width});
  final Listing listing;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final status = statusLabel(l);
    final muted = context.plaza.muted;
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        child: Press(
        child: InkWell(
        borderRadius: PRadius.all(PRadius.md),
        onTap: () => openListing(context, l),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(fit: StackFit.expand, children: [
              FlyFrom(id: l.id, url: l.cover, radius: PRadius.md, child: NetImage(l.cover, radius: PRadius.md)),
              if (status != null)
                ClipRRect(
                  borderRadius: PRadius.all(PRadius.md),
                  child: Container(
                    color: Colors.black.withValues(alpha: .4),
                    alignment: Alignment.center,
                    child: Text(status, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: Colors.white)),
                  ),
                ),
              if (l.isFeatured) const Positioned(left: 6, top: 9, child: FeaturedSticker()),
              Positioned(right: 6, top: 6, child: SaveButton(l)),
              if (l is MarketItem) Positioned(left: 6, bottom: isOurVideo(l.videoUrl) ? 38 : 8, child: CardDealSticker(l)),
              if (status == null && isOurVideo(l.videoUrl)) const Positioned(left: 6, bottom: 6, child: VideoSticker()),
            ]),
          ),
          const SizedBox(height: 8),
          CardPrice(l),
          const SizedBox(height: 1),
          Row(children: [
            Flexible(
              child: Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
            ),
            if (l.isVerified) ...[
              const SizedBox(width: 4),
              Icon(Icons.verified_rounded, size: 14, color: context.plaza.verified, semanticLabel: 'Verified'),
            ],
          ]),
          const SizedBox(height: 1),
          Text(
            l.place ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: muted),
          ),
        ]),
      ),
      ),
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
          AspectRatio(aspectRatio: 1, child: Skeleton(radius: PRadius.md)),
          SizedBox(height: 10),
          Skeleton(width: 90),
          SizedBox(height: 6),
          Skeleton(width: 140, height: 12),
        ]),
      );
}

/// Responsive 2–4 column grid of listings as a sliver.
class ListingGrid extends StatelessWidget {
  const ListingGrid({super.key, required this.items, this.loading = false, this.bottom = 100});
  final double bottom;
  final List<Listing> items;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cols = w > 1100 ? 4 : w > 720 ? 3 : 2;
    // A square photo with three lines under it, however big the person set their text
    final cell = (w - 32 - 12 * (cols - 1)) / cols;
    final t = context.text, scale = MediaQuery.textScalerOf(context);
    double line(TextStyle? s) => scale.scale(s?.fontSize ?? 14) * (s?.height ?? 1.3);
    final words = 12 + line(t.titleMedium) + line(t.bodyMedium) + line(t.bodySmall);
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 18,
          crossAxisSpacing: 12,
          mainAxisExtent: cell + words.ceilToDouble(),
        ),
        delegate: SliverChildBuilderDelegate(
          (_, i) => loading
              ? const ListingCardSkeleton()
              : Enter(id: 'grid:${items[i].id}', index: i % (cols * 3), child: ListingCard(items[i])),
          childCount: loading ? cols * 3 : items.length,
        ),
      ),
    );
  }
}
