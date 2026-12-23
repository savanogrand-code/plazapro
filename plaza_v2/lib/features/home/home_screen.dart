import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/ui.dart';
import '../campus/campus_picker.dart';
import '../notifications/notification_screens.dart';
import '../../core/config/env.dart';
import '../../core/widgets/plaza_logo.dart';

final homeHousingProvider = FutureProvider((ref) {
  final repo = ref.watch(repoProvider);
  return withoutBlocked(ref, () => repo.housing(limit: 10), (l) => l.ownerId);
});
final homeMarketProvider = FutureProvider((ref) {
  final repo = ref.watch(repoProvider);
  return withoutBlocked(ref, () => repo.market(limit: 10), (l) => l.ownerId);
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider).value;
    final firstName = me?.displayName.split(' ').first;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(homeHousingProvider);
          ref.invalidate(homeMarketProvider);
          await ref.read(homeHousingProvider.future);
        },
        child: CustomScrollView(slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 4, 0),
                child: Row(children: [
                  const PlazaMark(size: 30),
                  const SizedBox(width: 8),
                  Text('Plaza', style: context.text.displaySmall?.copyWith(color: context.plaza.accentText)),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Saved',
                    onPressed: () => context.push('/saved'),
                    icon: const Icon(Icons.favorite_border_rounded),
                  ),
                  if (ref.watch(currentUserIdProvider) != null) const NotificationBell(),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 10, 8),
              child: Row(children: [
                Expanded(
                  child: Text('${_greeting()}${firstName != null ? ', $firstName' : ''}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                ),
                const CampusChip(),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: SearchField(hint: 'Search lodges, gadgets, books…', readOnly: true, onTap: () => context.go('/market'))),
          SliverToBoxAdapter(child: _QuickActions()),
          SliverToBoxAdapter(
            child: SectionHeader('Lodges near campus', action: 'See all', onAction: () => context.go('/housing')),
          ),
          SliverToBoxAdapter(child: _Rail(ref.watch(homeHousingProvider), empty: 'No lodges listed yet')),
          SliverToBoxAdapter(
            child: SectionHeader('New in the market', action: 'See all', onAction: () => context.go('/market')),
          ),
          SliverToBoxAdapter(child: _Rail(ref.watch(homeMarketProvider), empty: 'Nothing for sale yet')),
          SliverToBoxAdapter(child: _TrustNote()),
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ]),
      ),
    );
  }
}

class _QuickActions extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(sectionsProvider).value ?? const <String, SectionInfo>{};
    bool hidden(String route) => sections[route.substring(1)]?.status == 'off' && !sections[route.substring(1)]!.canSee;
    final items = <(IconData, String, String)>[
      (Icons.apartment_outlined, 'Lodges', '/housing'),
      (Icons.storefront_outlined, 'Market', '/market'),
      (Icons.people_outline_rounded, 'Roommates', '/roommates'),
      if (!Env.lite) ...const [
        (Icons.menu_book_outlined, 'Study', '/study'),
        (Icons.ramen_dining_outlined, 'Food', '/food'),
        (Icons.handyman_outlined, 'Services', '/services'),
        (Icons.event_outlined, 'Events', '/events'),
      ],
    ]..removeWhere((i) => hidden(i.$3));
    final p = context.plaza;
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (icon, label, route) = items[i];
          return Material(
            color: context.colors.surface,
            shape: RoundedRectangleBorder(borderRadius: PRadius.all(PRadius.sm), side: BorderSide(color: p.line)),
            child: InkWell(
              borderRadius: PRadius.all(PRadius.sm),
              onTap: () => route == '/housing' || route == '/market' ? context.go(route) : context.push(route),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 18, color: p.accentText),
                  const SizedBox(width: 6),
                  Text(label, style: context.text.titleSmall),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail(this.value, {required this.empty});
  final AsyncValue<List<Listing>> value;
  final String empty;

  @override
  Widget build(BuildContext context) {
    const w = 156.0;
    return SizedBox(
      height: 236,
      child: value.when(
        loading: () => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: PSpace.page,
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, _) => const ListingCardSkeleton(width: w),
        ),
        error: (_, _) => Center(child: Text("Couldn't load", style: context.text.bodySmall)),
        data: (items) => items.isEmpty
            ? Center(child: Text(empty, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)))
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: PSpace.page,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => ListingCard(items[i], width: w),
              ),
      ),
    );
  }
}

class _TrustNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.shield_outlined, size: 18, color: context.plaza.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Inspect before you pay. Never send rent before seeing the place in person.',
                style: context.text.bodySmall?.copyWith(color: context.plaza.muted)),
          ),
        ]),
      );
}
