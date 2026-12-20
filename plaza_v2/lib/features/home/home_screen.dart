import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/ui.dart';
import '../notifications/notification_screens.dart';

final homeHousingProvider = FutureProvider((ref) => ref.watch(repoProvider).housing(limit: 10));
final homeMarketProvider = FutureProvider((ref) => ref.watch(repoProvider).market(limit: 10));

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
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_greeting()}${firstName != null ? ', $firstName' : ''}', style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)),
                      const SizedBox(height: 2),
                      Text("What's on at FULAFIA", style: context.text.headlineLarge),
                    ]),
                  ),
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
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverToBoxAdapter(child: SearchField(hint: 'Search lodges, gadgets, books…', readOnly: true, onTap: () => context.go('/market'))),
          SliverToBoxAdapter(child: _QuickActions()),
          SliverToBoxAdapter(
            child: SectionHeader('Lodges near campus', action: 'See all', onAction: () => context.go('/housing')),
          ),
          SliverToBoxAdapter(child: _Rail(ref.watch(homeHousingProvider), empty: 'No lodges listed yet')),
          SliverToBoxAdapter(
            child: SectionHeader('Fresh in the market', action: 'See all', onAction: () => context.go('/market')),
          ),
          SliverToBoxAdapter(child: _Rail(ref.watch(homeMarketProvider), empty: 'Nothing for sale yet')),
          SliverToBoxAdapter(child: _TrustCard()),
          const SliverToBoxAdapter(child: SizedBox(height: 120)),
        ]),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String)>[
      (Icons.apartment_rounded, 'Lodges', '/housing'),
      (Icons.storefront_rounded, 'Market', '/market'),
      (Icons.people_alt_rounded, 'Roommates', '/roommates'),
      (Icons.event_rounded, 'Events', '/events'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(children: [
        for (final (icon, label, route) in items)
          Expanded(
            child: InkWell(
              borderRadius: PRadius.all(PRadius.md),
              onTap: () => route == '/housing' || route == '/market' ? context.go(route) : context.push(route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(color: context.plaza.accentSoft, borderRadius: PRadius.all(PRadius.lg)),
                    child: Icon(icon, color: context.plaza.accentText),
                  ),
                  const SizedBox(height: 8),
                  Text(label, style: context.text.titleSmall),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail(this.value, {required this.empty});
  final AsyncValue<List<Listing>> value;
  final String empty;

  @override
  Widget build(BuildContext context) {
    const w = 200.0;
    return SizedBox(
      height: 262,
      child: value.when(
        loading: () => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: PSpace.page,
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (_, _) => const ListingCardSkeleton(width: w),
        ),
        error: (_, _) => Center(child: Text("Couldn't load", style: context.text.bodySmall)),
        data: (items) => items.isEmpty
            ? Center(child: Text(empty, style: context.text.bodyMedium?.copyWith(color: context.plaza.muted)))
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: PSpace.page,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) => ListingCard(items[i], width: w),
              ),
      ),
    );
  }
}

class _TrustCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: context.colors.onSurface, borderRadius: PRadius.all(PRadius.xl)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Inspect before you pay', style: context.text.headlineSmall?.copyWith(color: context.colors.surface)),
                const SizedBox(height: 6),
                Text('Never send rent before a physical inspection. Verified hosts carry a green badge.',
                    style: context.text.bodyMedium?.copyWith(color: context.colors.surface.withValues(alpha: .75))),
              ]),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.shield_outlined, size: 40, color: PColors.amberDark),
          ]),
        ),
      );
}
