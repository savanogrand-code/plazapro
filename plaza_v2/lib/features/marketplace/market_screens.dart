import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/data/models/models.dart';
import '../../core/providers.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/listing_card.dart';
import '../../core/widgets/listing_detail.dart';
import '../../core/widgets/ui.dart';

typedef MarketQuery = ({String? category, String query});

final marketFeedProvider = FutureProvider.family<List<MarketItem>, MarketQuery>(
  (ref, q) => ref.watch(repoProvider).market(category: q.category, query: q.query),
);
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
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = (category: _category, query: _query);
    final feed = ref.watch(marketFeedProvider(q));
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(marketFeedProvider(q).future),
        child: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 108,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(start: 20, bottom: 14),
              title: Text('Marketplace', style: context.text.headlineMedium),
            ),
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
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          SliverToBoxAdapter(
            child: PillRow(options: marketCategories, selected: _category, onSelect: (v) => setState(() => _category = v)),
          ),
          ...feed.when(
            loading: () => [const ListingGrid(items: [], loading: true)],
            error: (e, _) => [SliverFillRemaining(child: ErrorState(onRetry: () => ref.invalidate(marketFeedProvider(q))))],
            data: (items) => items.isEmpty
                ? [
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(icon: Icons.storefront_outlined, title: 'Nothing here yet', message: 'Be the first to list something in this category.'),
                    ),
                  ]
                : [ListingGrid(items: items)],
          ),
        ]),
      ),
    );
  }
}

class MarketDetailScreen extends ConsumerWidget {
  const MarketDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(marketByIdProvider(id)).when(
          loading: () => const DetailLoading(),
          error: (_, _) => Scaffold(appBar: AppBar(), body: ErrorState(onRetry: () => ref.invalidate(marketByIdProvider(id)))),
          data: (m) => m == null
              ? Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off_rounded, title: 'Item not found', message: 'It may have been removed.'))
              : ListingDetail(
                  listing: m,
                  headline: naira(m.price),
                  tags: [
                    Tag(conditions[m.condition] ?? titleCase(m.condition), tone: BadgeTone.accent),
                    Tag(titleCase(m.category)),
                    if (m.isSold) const Tag('Sold', tone: BadgeTone.dark),
                  ],
                  facts: [
                    if (m.place != null) (Icons.place_outlined, 'Meet-up', m.place!),
                    (Icons.schedule_rounded, 'Listed', timeAgo(m.createdAt)),
                  ],
                  primaryAction: m.isSold ? null : 'Message seller',
                  ownerAction: m.isSold
                      ? null
                      : (label: 'Mark as sold', run: () async {
                          await ref.read(repoProvider).markSold(m.id);
                          ref.invalidate(marketByIdProvider(id));
                          ref.invalidate(marketFeedProvider);
                        }),
                ),
        );
  }
}
