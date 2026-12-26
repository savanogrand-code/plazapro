import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/campus.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/person_menu.dart';
import '../../core/utils/share.dart';
import '../../core/widgets/ui.dart';
import '../shop/whatsapp.dart';
import 'reviews_section.dart';

final personListingsProvider = FutureProvider.autoDispose.family<List<Listing>, String>((ref, id) => ref.watch(repoProvider).activeListingsOf(id));

/// Opened from someone's own shop link.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key, required this.link});
  final String link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(shopProvider(link));
    if (s.value case final s?) return PublicProfileScreen(id: s.id);
    return Scaffold(
      appBar: PlazaBar(
        leading: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.canPop() ? context.pop() : context.go('/')),
      ),
      body: s.isLoading
          ? const Center(child: CircularProgressIndicator())
          : s.hasError
              ? ErrorState(onRetry: () => ref.invalidate(shopProvider(link)))
              : EmptyState(icon: Icons.storefront_outlined, title: "We can't find this shop", message: 'Check the link, or look around the market.', action: 'Open the market', onAction: () => context.go('/market')),
    );
  }
}

/// What anyone can see about a person. Phone numbers and emails are never shown here.
class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = ref.watch(profileProvider(id));
    final p = person.value, shop = ref.watch(shopProvider(id)).value;
    final bar = PlazaBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
      ),
      actions: [
        if (p != null) ...[
          Builder(
            builder: (c) => IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => sharePlaza(c, path: '/shop/${shop?.link ?? id}', text: '${p.displayName} on Plaza'),
            ),
          ),
          PersonMenu(id: id, name: p.displayName),
        ],
      ],
    );
    if (p == null) {
      return Scaffold(
        appBar: bar,
        body: person.isLoading
            ? const Center(child: CircularProgressIndicator())
            : person.hasError
                ? ErrorState(onRetry: () => ref.invalidate(profileProvider(id)))
                : const EmptyState(icon: Icons.person_off_outlined, title: 'This person is no longer on Plaza'),
      );
    }
    final campus = ref.watch(campusesProvider).value?.where((c) => c.id == p.campusId).firstOrNull;
    final about = [campus?.shortName, p.department, if (p.level?.isNotEmpty ?? false) '${p.level} Level'].whereType<String>().where((s) => s.trim().isNotEmpty);
    final muted = context.text.bodyMedium?.copyWith(color: context.plaza.muted);
    final listings = ref.watch(personListingsProvider(id));

    return Scaffold(
      appBar: bar,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(children: [
              Avatar(url: p.avatarUrl, initials: p.initials, size: 92),
              const SizedBox(height: 14),
              Text(p.displayName, style: context.text.headlineLarge, textAlign: TextAlign.center),
              if (p.isVerified) ...[
                const SizedBox(height: 8),
                Tag('Verified', icon: Icons.verified_rounded, tone: BadgeTone.verified),
              ],
              const SizedBox(height: 8),
              RatingLine(id),
              const SizedBox(height: 8),
              if (about.isNotEmpty) Text(about.join(' · '), style: muted, textAlign: TextAlign.center),
              Text('On Plaza since ${p.createdAt.year}', style: muted),
              if (p.bio?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: 14),
                Text(p.bio!.trim(), style: context.text.bodyLarge, textAlign: TextAlign.center),
              ],
              if (shop?.whatsapp ?? false) ...[
                const SizedBox(height: 18),
                WhatsAppButton(owner: id, name: p.displayName, label: 'Chat on WhatsApp'),
              ],
            ]),
          ),
        ),
        SliverToBoxAdapter(child: ReviewsSection(id)),
        const SliverToBoxAdapter(child: SectionHeader('Listings')),
        ...listings.when(
          loading: () => [const ListingGrid(items: [], loading: true)],
          error: (_, _) => [SliverToBoxAdapter(child: ErrorState(onRetry: () => ref.invalidate(personListingsProvider(id))))],
          data: (items) => items.isEmpty
              ? [const SliverToBoxAdapter(child: EmptyState(icon: Icons.storefront_outlined, title: 'Nothing listed right now'))]
              : [ListingGrid(items: items)],
        ),
      ]),
    );
  }
}
