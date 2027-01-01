import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/motion/moves.dart';
import '../../core/front.dart';
import '../../core/data/models/models.dart';
import '../../core/feed.dart';
import '../../core/providers.dart';
import '../../core/tapped.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/listing_detail.dart';
import '../../core/widgets/post_filter.dart';
import '../../core/widgets/ui.dart';
import '../friday/friday_data.dart';
import '../moving/moving_data.dart';
import '../moving/moving_widgets.dart';
import '../wanted/wanted_widgets.dart';

typedef MarketQuery = ({String? category, String query, PostFilter filter});

final marketFeedProvider = AsyncNotifierProvider.family<FeedNotifier<MarketItem>, Feed<MarketItem>, MarketQuery>((q) => FeedNotifier((ref) {
      final repo = ref.watch(repoProvider);
      return (
        name: q.query.trim().isEmpty && q.filter == noFilter ? 'market.${repo.campusId}.${q.category ?? 'all'}' : null,
        rows: (from) => repo.market(category: q.category, query: q.query, filter: q.filter, from: from),
      );
    }, read: MarketItem.fromJson, id: (l) => l.id, owner: (l) => l.ownerId));

/// The whole market, newest first. Home shows the start of it, so opening the market from there is instant.
const MarketQuery allMarket = (category: null, query: '', filter: noFilter);
final marketByIdProvider = FutureProvider.family<MarketItem?, String>((ref, id) => ref.watch(repoProvider).marketById(id));

const marketCategories = {
  null: 'All',
  'electronics': 'Electronics',
  'books': 'Books',
  'furniture': 'Furniture',
  'appliances': 'Appliances',
  'fashion': 'Fashion',
  'other': 'Other',
};

const conditions = {'new': 'New', 'like_new': 'Like new', 'good': 'Good', 'used': 'Used', 'fair': 'Fair'};

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});
  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  String? _category;
  String _query = '';
  PostFilter _filter = noFilter;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (category: _category, query: _query, filter: _filter);
    final feed = ref.watch(marketFeedProvider(q));
    final search = (section: 'market', words: _query, category: _category, filter: _filter);
    for (final c in marketCategories.keys) {
      onFrontAsk(context, ref, 'category:${c ?? ''}', () => setState(() => _category = c));
    }
    return Scaffold(
      body: PlazaRefresh(
        onRefresh: () {
          ref.invalidate(movingFeedProvider);
          return ref.refresh(marketFeedProvider(q).future);
        },
        child: MoreOnScroll(onMore: () => ref.read(marketFeedProvider(q).notifier).more(), child: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: 16,
            title: Text('Marketplace', style: context.text.headlineMedium),
          ),
          SliverToBoxAdapter(
            child: SearchField(
              hint: 'Search gadgets, books, furniture…',
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _query = v));
              },
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
          SliverToBoxAdapter(
            child: PillRow(options: marketCategories, selected: _category, onSelect: (v) => setState(() => _category = v)),
          ),
          if (q == allMarket) const SliverToBoxAdapter(child: MovingRail()),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
              child: Row(children: [
                Expanded(child: Text(feed.value?.count('item', 'items') ?? ' ', style: context.text.bodySmall)),
                FilterPill(filter: _filter, section: 'market', conditions: conditions, onChanged: (f) => setState(() => _filter = f)),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: SearchTools(search)),
          ...feed.when(
            loading: () => [const ListingGrid(items: [], loading: true)],
            error: (e, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(marketFeedProvider(q))))],
            data: (f) => f.items.isEmpty && !f.more
                ? [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _query.trim().isEmpty && _filter.count == 0
                          ? const EmptyState(icon: Icons.storefront_outlined, title: 'Nothing here yet', message: 'Be the first to list something in this category.')
                          : NothingMatches(
                              search,
                              icon: Icons.search_off_rounded,
                              title: 'Nothing matches',
                              message: 'Try fewer words, or widen the price and area.',
                              onClear: () => setState(() => _filter = noFilter),
                            ),
                    ),
                  ]
                : [ListingGrid(items: f.items, bottom: 0), FeedEnd(f, onRetry: () => ref.read(marketFeedProvider(q).notifier).more(again: true))],
          ),
        ])),
      ),
    );
  }
}

class MarketDetailScreen extends ConsumerWidget {
  const MarketDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deal = ref.watch(dealProvider(id));
    return ref.watch(marketByIdProvider(id)).orTapped(id).when(
          loading: () => const DetailLoading(),
          error: (_, _) => Scaffold(appBar: PlazaBar(), body: ErrorState(onRetry: () => ref.invalidate(marketByIdProvider(id)))),
          data: (m) => m == null
              ? Scaffold(appBar: PlazaBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Item not found', message: 'It may have been removed.'))
              : ListingDetail(
                  listing: m,
                  headline: naira(deal?.price ?? m.price),
                  banner: m.saleId == null ? null : PartOfSale(m.saleId!),
                  tags: [
                    if (deal != null) Tag('Friday Drop · was ${naira(deal.was)}', tone: BadgeTone.accent, icon: Icons.local_fire_department_rounded),
                    Tag(conditions[m.condition] ?? titleCase(m.condition), tone: BadgeTone.accent),
                    Tag(titleCase(m.category)),
                    if (statusLabel(m) case final s?) Tag(s, tone: BadgeTone.dark),
                  ],
                  facts: [
                    if ((m.place ?? '').isNotEmpty) (Icons.place_outlined, 'Meet-up', m.place!),
                    (Icons.schedule_rounded, 'Listed', timeAgo(m.createdAt)),
                  ],
                  primaryAction: m.status == 'active' ? 'Message seller' : null,
                  onChanged: () {
                    ref.invalidate(marketFeedProvider);
                    ref.invalidate(marketByIdProvider(id));
                    ref.invalidate(myListingsProvider);
                    if (m.saleId != null) ref.invalidate(movingByIdProvider(m.saleId!));
                  },
                ),
        );
  }
}
